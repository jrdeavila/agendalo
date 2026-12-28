# Todo corre dentro del contenedor `dev`: no hace falta Flutter/Java/Node en el host.
DC  := docker compose
RUN := $(DC) exec dev
BASE_HREF ?= /
# El contenedor no tiene salida IPv6: sin esto firebase-tools falla a ratos (auth.firebase.tools/attest).
FB  := $(DC) exec -e NODE_OPTIONS=--dns-result-order=ipv4first

.PHONY: up down shell deps test test-jobs test-rules web pages build emulators seed deploy-rules deploy login cloudinary-setup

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
web:         ## App en http://localhost:8090 contra PRODUCCIÓN (make web EMU=1 usa los emuladores)
	# --no-web-experimental-hot-reload: con el formato nuevo (Flutter 3.44) solo la PRIMERA carga
	# del navegador ejecuta main(); al recargar la página se queda en el splash para siempre.
	$(DC) exec -it dev bash -c 'cd app && flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8090 --no-web-experimental-hot-reload $(if $(EMU),--dart-define=USE_EMULATORS=true)'
build:       ## Build de producción (GitHub Pages: make build BASE_HREF=/agendalo/)
	$(RUN) bash -c 'cd app && flutter build web --release --pwa-strategy=offline-first --base-href $(BASE_HREF)'
pages:       ## Como en producción (manifest por negocio) contra los emuladores: http://localhost:8788
	$(RUN) bash -c 'cd app && flutter build web --release --base-href / --dart-define=USE_EMULATORS=true'
	$(DC) exec -it dev npx --yes wrangler@4 pages dev app/build/web --ip 0.0.0.0 --port 8788 \
	  --binding FIRESTORE_BASE="http://127.0.0.1:8080/v1/projects/demo-citas/databases/(default)/documents"
emulators:   ## Emuladores Auth + Firestore + Hosting, UI en http://localhost:4000
	$(DC) exec -it dev firebase emulators:start --project demo-citas --import=./.emulator-data --export-on-exit
seed:        ## Datos de prueba en los emuladores (usuarios dueno@demo.co, etc.)
	$(RUN) bash -c 'cd jobs && FIRESTORE_EMULATOR_HOST=localhost:8080 FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 GCLOUD_PROJECT=demo-citas node seed-emulator.js'
cloudinary-setup: ## Preset sin firma + fotos base en Cloudinary (claves en .env)
	$(RUN) bash -c 'cd jobs && node cloudinary-setup.js'
login:
	$(FB) -it dev firebase login --no-localhost
deploy-rules:
	$(FB) dev firebase deploy --only firestore
deploy: build
	$(FB) dev firebase deploy --only hosting
