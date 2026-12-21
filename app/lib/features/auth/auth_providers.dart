import 'package:firebase_auth/firebase_auth.dart';

/// Mensaje en español para errores de Firebase Auth.
String authErrorMessage(Object e) {
  if (e is! FirebaseAuthException) return 'Algo salió mal. Intenta de nuevo.';
  return switch (e.code) {
    'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-login-credentials' =>
      'Correo o contraseña incorrectos',
    'invalid-email' => 'Ese correo no se ve bien',
    'user-disabled' => 'Esta cuenta está desactivada',
    'too-many-requests' => 'Demasiados intentos. Espera un momento.',
    'email-already-in-use' => 'Ese correo ya tiene una cuenta. Inicia sesión.',
    'weak-password' => 'La contraseña es muy débil',
    'network-request-failed' => 'No hay conexión con el servidor',
    _ => 'No pudimos continuar (${e.code})',
  };
}
