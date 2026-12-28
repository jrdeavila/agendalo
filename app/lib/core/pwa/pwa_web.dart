import 'dart:convert';
import 'dart:js_interop';

import 'pwa.dart';

@JS('agendaloPwa')
external _Pwa? get _pwa;

extension type _Pwa(JSObject _) implements JSObject {
  external bool canInstall();
  external bool isStandalone();
  external bool isIos();
  external String pushPermission();
  external JSPromise<JSBoolean> install();
  external JSPromise<JSBoolean> isSubscribed(String slug);
  external JSPromise<JSString> subscribe(String slug, String vapidKey);
}

bool get canInstallApp => _pwa?.canInstall() ?? false;
bool get isStandaloneApp => _pwa?.isStandalone() ?? false;
bool get isIosBrowser => _pwa?.isIos() ?? false;
String get pushPermission => _pwa?.pushPermission() ?? 'unsupported';

Future<bool> installApp() async => (await _pwa?.install().toDart)?.toDart ?? false;

Future<bool> isPushSubscribed(String slug) async => (await _pwa?.isSubscribed(slug).toDart)?.toDart ?? false;

/// Llamar directamente desde un toque: el navegador solo así muestra el permiso.
Future<PushSubscription> subscribePush(String slug) async {
  final json = jsonDecode((await _pwa!.subscribe(slug, vapidPublicKey).toDart).toDart) as Map<String, dynamic>;
  return (
    id: json['id'] as String,
    endpoint: json['endpoint'] as String,
    p256dh: json['p256dh'] as String,
    auth: json['auth'] as String,
  );
}
