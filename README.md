# Citas para establecimientos locales (Valledupar)

SaaS de agendamiento para barberías, spas, etc. Flutter Web (PWA) + Firebase plan **Spark** (gratis).
Plan completo: ver el plan aprobado (fases 0–5).

## Estructura
| Carpeta | Qué hay |
|---|---|
| `app/` | App Flutter web (PWA): tema, motion, componentes, login, registro, galería |
| `docker/`, `docker-compose.yml`, `Makefile` | Entorno de desarrollo: no requiere nada instalado salvo Docker |
| `firebase/` | `firestore.rules`, índices y tests de reglas |
| `jobs/` | Cron de recordatorios (Node + firebase-admin) |
| `.github/workflows/cron.yml` | Ejecuta `jobs/` cada 30 min |

## Desarrollo (todo en Docker)
```bash
make up        # construye y levanta el contenedor (Flutter + Java 25 + Node 22 + firebase-tools)
make deps      # dependencias de jobs/, firebase/ y app/
make test      # tests de jobs + reglas de Firestore en el emulador
make web       # app en http://localhost:8090
make emulators # Auth + Firestore + Hosting, UI en http://localhost:4000
make shell     # bash dentro del contenedor (flutter test, flutter analyze…)
```

## Puesta en marcha de Firebase (una sola vez)
1. Crear el proyecto en https://console.firebase.google.com (plan Spark).
2. Activar **Authentication**: Email/Password, Google y Anónimo.
3. Crear **Firestore** (región `southamerica-east1` o `us-east1`).
4. `firebase login && firebase use --add` y luego `firebase deploy --only firestore`.
5. **Cloud Messaging** → Web Push certificates → generar el par de claves VAPID (lo usa la app).
6. Cuentas de servicio → generar una clave JSON → guardarla en GitHub como secret
   `FIREBASE_SERVICE_ACCOUNT` (nunca subirla al repo).
7. Crear el documento `platformAdmins/{tuUid}` desde la consola para tener acceso de super-admin.

## Probar el cron sin enviar nada
En GitHub → Actions → "Recordatorios (cron)" → Run workflow con `dry_run = 1`.
