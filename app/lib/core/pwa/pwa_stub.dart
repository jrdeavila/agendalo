import 'pwa.dart';

/// Fuera del navegador (tests en la VM) no hay instalación ni push.
bool get canInstallApp => false;
bool get isStandaloneApp => false;
bool get isIosBrowser => false;
bool get isAndroidBrowser => false;
String get pushPermission => 'unsupported';
Future<void> showPushWelcome(String slug, String title, String body) async {}
Future<bool> installApp() async => false;
Future<bool> isPushSubscribed(String slug) async => false;
Future<PushSubscription> subscribePush(String slug) async => throw UnsupportedError('El push solo funciona en web');
