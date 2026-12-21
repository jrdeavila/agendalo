import 'package:firebase_core/firebase_core.dart';

/// Proyecto de producción `agendalo-vdup` (plan Spark).
/// La config web de Firebase no es secreta: el acceso lo controlan firestore.rules y Auth.
/// Se regenera con: firebase apps:sdkconfig WEB 1:1096908078903:web:a2323c17e55814746f24b2
class DefaultFirebaseOptions {
  static const web = FirebaseOptions(
    apiKey: 'AIzaSyD3weQzKIQ5B9S5Lk6UvYOL5-MOfyJ5rc0',
    appId: '1:1096908078903:web:a2323c17e55814746f24b2',
    messagingSenderId: '1096908078903',
    projectId: 'agendalo-vdup',
    authDomain: 'agendalo-vdup.firebaseapp.com',
    storageBucket: 'agendalo-vdup.firebasestorage.app',
  );
}
