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

## Producción
- **App:** https://jrdeavila.github.io/agendalo/ (GitHub Pages; `.github/workflows/pages.yml` publica en cada push a `main`).
- **Firebase:** proyecto `agendalo-vdup` (plan Spark, Firestore en `nam5`). Config web en `app/lib/core/firebase/firebase_options.dart`.
  En debug (`make web`) la app usa los emuladores; en release, el proyecto real.

```bash
make login          # firebase login dentro del contenedor (una vez)
make deploy-rules   # reglas e índices de Firestore
make build BASE_HREF=/agendalo/   # mismo build que publica la Action
```

Pasos manuales en la consola (ya hechos una vez, por si se recrea el proyecto):
1. Authentication → activar **Correo/contraseña** y agregar `jrdeavila.github.io` a dominios autorizados.
2. Cuentas de servicio → generar clave JSON → `gh secret set FIREBASE_SERVICE_ACCOUNT < clave.json`
   (nunca subirla al repo) y luego `gh workflow enable cron.yml`.
3. Cloud Messaging → Web Push certificates → par de claves VAPID (para cuando la app registre push).
4. Crear el documento `platformAdmins/{tuUid}` para tener acceso de super-admin.

## Probar el cron sin enviar nada
En GitHub → Actions → "Recordatorios (cron)" → Run workflow con `dry_run = 1`.
