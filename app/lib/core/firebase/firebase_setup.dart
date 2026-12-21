import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';

/// En debug se usan los emuladores locales (make emulators).
/// Para probar desde el celular en la misma red: --dart-define=EMULATOR_HOST=192.168.x.x
const useEmulators = bool.fromEnvironment('USE_EMULATORS', defaultValue: kDebugMode);
const emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

/// Proyecto "demo-*": el emulador lo acepta sin proyecto real. En release se usa el proyecto real.
const _demoOptions = FirebaseOptions(
  apiKey: 'demo-api-key',
  appId: '1:000000000000:web:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-citas',
  authDomain: 'demo-citas.firebaseapp.com',
);

Future<void> initFirebase() async {
  await Firebase.initializeApp(options: useEmulators ? _demoOptions : DefaultFirebaseOptions.web);
  // OJO: no activar `Settings(persistenceEnabled: true)` en web: con IndexedDB los listeners
  // nunca emitían (el panel quedaba en carga infinita). Firestore web usa caché en memoria:
  // las escrituras sin conexión se encolan mientras la pestaña siga abierta.
  if (useEmulators) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
  }
}
