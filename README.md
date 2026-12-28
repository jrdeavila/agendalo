# Citas para establecimientos locales (Valledupar)

SaaS de agendamiento para barberías, spas, etc. Flutter Web (PWA) + Firebase plan **Spark** (gratis).
Plan completo: ver el plan aprobado (fases 0–5).

## Estructura
| Carpeta | Qué hay |
|---|---|
| `app/` | App Flutter web (PWA): tema, motion, componentes, login, registro, galería |
| `docker/`, `docker-compose.yml`, `Makefile` | Entorno de desarrollo: no requiere nada instalado salvo Docker |
| `firebase/` | `firestore.rules`, índices y tests de reglas |
| `jobs/` | Cron de recordatorios (Node + firebase-admin) y `cloudinary-setup.js` |
| `cloudinary-base/` | Originales de las fotos base que se sirven desde Cloudinary |
| `.github/workflows/cron.yml` | Ejecuta `jobs/` cada 30 min |
| `deploy/cron-trigger/` | Worker de Cloudflare que lanza ese cron cada 30 min (el reloj de GitHub no es fiable) |

## Desarrollo (todo en Docker)
```bash
make up        # construye y levanta el contenedor (Flutter + Java 25 + Node 22 + firebase-tools)
make deps      # dependencias de jobs/, firebase/ y app/
make test      # tests de jobs + reglas de Firestore en el emulador
make web       # app en http://localhost:8090 contra PRODUCCIÓN (datos reales)
make web EMU=1 # la misma app contra los emuladores
make emulators # Auth + Firestore + Hosting, UI en http://localhost:4000
make shell     # bash dentro del contenedor (flutter test, flutter analyze…)
```

## Producción
- **App:** Cloudflare Pages (`.github/workflows/pages.yml` publica en cada push a `main` cuando existe la variable `APP_URL`).
  GitHub Pages queda solo como redirección de los enlaces viejos.
- **Firebase:** proyecto `agendalo-vdup` (plan Spark, Firestore en `nam5`). Config web en `app/lib/core/firebase/firebase_options.dart`.
  La app usa el proyecto real también en debug; los emuladores son opcionales (`make web EMU=1`).
- **Ingreso:** el equipo, con Google en `/panel`. Los clientes reservan en `/n/<link>/reservar`, sin cuenta o con Google (opcional).
- **App por negocio:** `functions/n/[slug]/[[path]].js` entrega el manifest (nombre y logo) y el `index.html` de cada negocio,
  así cada uno se instala y notifica por separado. Se prueba en local con `make pages` (http://localhost:8788).
- **Avisos:** Web Push (VAPID). Los envía `jobs/` a las citas **confirmadas** de quien activó los avisos;
  a los demás se les escribe desde Recordatorios → "Citas por recordar" (WhatsApp).

### Poner en marcha (una vez)
1. Cloudflare: crear un proyecto Pages (Direct Upload) y un token con permiso *Cloudflare Pages: Edit*.
2. GitHub: secretos `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `FIREBASE_SERVICE_ACCOUNT` y `VAPID_PRIVATE_KEY`
   (está en `.env`); variables `APP_URL` (p. ej. `https://agendalo-670.pages.dev`) y, si el proyecto no se llama `agendalo`, `CF_PAGES_PROJECT`.
3. Firebase Authentication → dominios autorizados: agregar el dominio de Cloudflare.
4. `make deploy-rules`, publicar y `gh workflow enable cron.yml`.

```bash
make login          # firebase login dentro del contenedor (una vez)
make deploy-rules   # reglas e índices de Firestore
make build BASE_HREF=/agendalo/   # mismo build que publica la Action
```

### Imágenes (Cloudinary, cloud `yfyo77ma`)
- Fotos base: `agendalo/base/<nombre>` (login, tablero, galería de servicios). Originales en `cloudinary-base/`.
- Subidas del dueño (servicios, logo, equipo): directo desde el navegador con el preset **sin firma**
  `agendalo_unsigned` a `agendalo/uploads/<bizId>/{services|logo|staff}`. Solo jpg/png/webp; se guardan a máx. 1600 px.
- Las reglas de Firestore solo aceptan imágenes de este cloud o de `agendalo/base/`.
- Configurar o reparar (idempotente): copiar `.env.example` a `.env` con una API key de rol Admin y correr
  `make cloudinary-setup`. El secret nunca va a la app ni al repo.

Pasos manuales en la consola (ya hechos una vez, por si se recrea el proyecto):
1. Authentication → activar **Google** y **Anónimo** (dejar desactivado Correo/contraseña) y agregar el dominio publicado a dominios autorizados.
2. Cuentas de servicio → generar clave JSON → `gh secret set FIREBASE_SERVICE_ACCOUNT < clave.json`
   (nunca subirla al repo) y luego `gh workflow enable cron.yml`.
3. Crear el documento `platformAdmins/{tuUid}` para tener acceso de super-admin (panel en `/#/admin`: activar y suspender negocios).
   Cada negocio nuevo tiene 15 días de prueba; al vencer queda bloqueado hasta activarlo.

## Disparador del cron (una vez)
1. Token de GitHub *fine-grained*, solo para este repositorio, con **Actions: Read and write**. Anota cuándo vence.
2. El token de Cloudflare (`CLOUDFLARE_API_TOKEN`) necesita además **Workers Scripts: Edit**.
3. Publicar el Worker: Actions → "Publicar disparador del cron" (o `git push` con cambios en `deploy/cron-trigger/`).
4. Cloudflare → Workers & Pages → `agendalo-cron` → Settings → Variables and Secrets → secreto `GITHUB_TOKEN`.

## Probar el cron sin enviar nada
En GitHub → Actions → "Recordatorios (cron)" → Run workflow con `dry_run = 1`.
