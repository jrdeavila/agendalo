// Instalación y avisos push de cada negocio. La app lo llama desde lib/core/pwa/.
(function () {
  var prompt = null;
  // Chrome lo dispara antes de que cargue Flutter: hay que guardarlo.
  window.addEventListener('beforeinstallprompt', function (e) { e.preventDefault(); prompt = e; });

  var scope = function (slug) { return '/n/' + slug + '/'; };
  var supported = function () {
    return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  };
  var bytes = function (base64) {
    var s = atob(base64.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((base64.length + 3) % 4));
    return Uint8Array.from(s, function (c) { return c.charCodeAt(0); });
  };
  var activated = function (reg) {
    if (reg.active) return Promise.resolve(reg);
    return new Promise(function (resolve) {
      var w = reg.installing || reg.waiting;
      w.addEventListener('statechange', function () { if (w.state === 'activated') resolve(reg); });
    });
  };

  window.agendaloPwa = {
    canInstall: function () { return prompt !== null; },
    install: function () {
      if (!prompt) return Promise.resolve(false);
      var p = prompt;
      prompt = null;
      p.prompt();
      return p.userChoice.then(function (r) { return r.outcome === 'accepted'; });
    },
    isStandalone: function () {
      return matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
    },
    isIos: function () {
      return /iPad|iPhone|iPod/.test(navigator.userAgent) ||
        (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    },
    isAndroid: function () { return /Android/i.test(navigator.userAgent); },
    // Aviso inmediato tras activar: sirve de prueba y para llegar a sus ajustes.
    showWelcome: function (slug, title, body) {
      return navigator.serviceWorker.getRegistration(scope(slug)).then(function (reg) {
        if (reg) return reg.showNotification(title, {
          body: body, icon: '/icons/Icon-192.png', badge: '/icons/badge-72.png',
          tag: 'bienvenida-' + slug, renotify: true, vibrate: [200, 100, 200],
          data: { link: scope(slug) + 'mis-citas' },
        });
      });
    },
    pushPermission: function () { return supported() ? Notification.permission : 'unsupported'; },
    isSubscribed: function (slug) {
      if (!supported() || Notification.permission !== 'granted') return Promise.resolve(false);
      return navigator.serviceWorker.getRegistration(scope(slug)).then(function (reg) {
        // getRegistration devuelve la de alcance más cercano: confirmar que es la de este negocio.
        if (!reg || new URL(reg.scope).pathname !== scope(slug)) return false;
        return reg.pushManager.getSubscription().then(function (s) { return s !== null; });
      });
    },
    // Debe llamarse desde un toque: pide el permiso antes de cualquier espera.
    subscribe: async function (slug, vapidKey) {
      if (!supported()) throw new Error('unsupported');
      if ((await Notification.requestPermission()) !== 'granted') throw new Error('denied');
      var reg = await activated(await navigator.serviceWorker.register('/push-sw.js', { scope: scope(slug) }));
      var sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(vapidKey) });
      var json = sub.toJSON();
      var hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(json.endpoint));
      var id = Array.from(new Uint8Array(hash), function (b) { return b.toString(16).padStart(2, '0'); }).join('');
      return JSON.stringify({ id: id, endpoint: json.endpoint, p256dh: json.keys.p256dh, auth: json.keys.auth });
    },
  };
})();
