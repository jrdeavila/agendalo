import 'package:firebase_auth/firebase_auth.dart';

/// Único método de ingreso. En web abre la ventana emergente de Google, así que
/// debe llamarse directamente desde el toque del usuario o el navegador la bloquea.
Future<UserCredential> signInWithGoogle() => FirebaseAuth.instance
    .signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));

/// Mensaje en español para errores de Firebase Auth; `null` si la persona cerró la ventana.
String? authErrorMessage(Object e) {
  if (e is! FirebaseAuthException) return 'Algo salió mal. Intenta de nuevo.';
  return switch (e.code) {
    'popup-closed-by-user' || 'cancelled-popup-request' || 'user-cancelled' => null,
    'popup-blocked' => 'El navegador bloqueó la ventana de Google. Permite las ventanas emergentes.',
    'user-disabled' => 'Esta cuenta está desactivada',
    'too-many-requests' => 'Demasiados intentos. Espera un momento.',
    'network-request-failed' => 'No hay conexión con el servidor',
    _ => 'No pudimos continuar (${e.code})',
  };
}
