import 'pwa.dart';

/// Fuera del navegador (tests en la VM) no hay instalación ni push.
bool get canInstallApp => false;
bool get isStandaloneApp => false;
bool get isIosBrowser => false;
String get pushPermission => 'unsupported';
Future<bool> installApp() async => false;
Future<bool> isPushSubscribed(String slug) async => false;
Future<PushSubscription> subscribePush(String slug) async => throw UnsupportedError('El push solo funciona en web');
