# Todo corre dentro del contenedor `dev`: no hace falta Flutter/Java/Node en el host.
DC  := docker compose
RUN := $(DC) exec dev

.PHONY: up down shell deps test test-jobs test-rules web build emulators seed deploy-rules deploy login

up:          ## Construye y levanta el contenedor de desarrollo
	$(DC) up -d --build
down:
	$(DC) down
shell:       ## Shell dentro del contenedor
	$(RUN) bash
deps:        ## Instala dependencias de jobs/, firebase/ y app/
	$(RUN) bash -c 'cd jobs && npm ci && cd ../firebase && npm ci && cd ../app && (test -f pubspec.yaml && flutter pub get || true)'
test: test-jobs test-rules
test-jobs:
	$(RUN) bash -c 'cd jobs && npm test'
test-rules:  ## Tests de reglas (usa los emuladores si ya están corriendo; si no, los levanta)
	$(RUN) bash -c 'cd firebase && if curl -s -o /dev/null localhost:8080; then FIRESTORE_EMULATOR_HOST=localhost:8080 node --test test/*.test.js; else npm test; fi'
web:         ## App en http://localhost:8090 con hot restart (r / R en la terminal)
	# --no-web-experimental-hot-reload: con el formato nuevo (Flutter 3.44) solo la PRIMERA carga
	# del navegador ejecuta main(); al recargar la página se queda en el splash para siempre.
	$(DC) exec -it dev bash -c 'cd app && flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8090 --no-web-experimental-hot-reload'
build:
	$(RUN) bash -c 'cd app && flutter build web --release --pwa-strategy=offline-first'
emulators:   ## Emuladores Auth + Firestore + Hosting, UI en http://localhost:4000
	$(DC) exec -it dev firebase emulators:start --project demo-citas --import=./.emulator-data --export-on-exit
seed:        ## Datos de prueba en los emuladores (usuarios dueno@demo.co / demo1234, etc.)
	$(RUN) bash -c 'cd jobs && FIRESTORE_EMULATOR_HOST=localhost:8080 FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 GCLOUD_PROJECT=demo-citas node seed-emulator.js'
login:
	$(DC) exec -it dev firebase login --no-localhost
deploy-rules:
	$(RUN) firebase deploy --only firestore
deploy: build
	$(RUN) firebase deploy --only hosting
