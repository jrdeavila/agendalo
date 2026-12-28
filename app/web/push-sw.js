// Service worker de avisos. Se registra una vez por negocio (scope /n/<slug>/),
// así cada app instalada recibe y muestra solo sus propias notificaciones.
self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('push', (event) => {
  const data = event.data ? event.data.json() : {};
  event.waitUntil(self.registration.showNotification(data.title ?? 'Recordatorio', {
    body: data.body,
    icon: data.icon ?? '/icons/Icon-192.png',
    badge: '/icons/badge-72.png',
    tag: data.tag,
    // Sin esto, un aviso repetido reemplaza al anterior en silencio.
    renotify: !!data.tag,
    vibrate: [200, 100, 200],
    data: { link: data.link ?? self.registration.scope },
  }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const url = new URL(event.notification.data.link, self.location.origin).href;
  event.waitUntil((async () => {
    const open = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const same = open.find((c) => c.url === url);
    return same ? same.focus() : self.clients.openWindow(url);
  })());
});
