/// Instalación como app y suscripción push (ver web/pwa.js).
library;

export 'pwa_stub.dart' if (dart.library.js_interop) 'pwa_web.dart';

/// Parte pública del par VAPID; la privada solo la tiene el cron (jobs/).
const vapidPublicKey = 'BIejNaoJRNzYq6mxCsuS97PUYvwFBlnxoGPp-XWmdrApYt6eMWSYKnhthLprvn8fAJnhLBPCjGgppgI_ZrV_o1E';

/// Suscripción push de este navegador para un negocio.
typedef PushSubscription = ({String id, String endpoint, String p256dh, String auth});
