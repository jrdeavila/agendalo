import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/session.dart';
import '../auth/auth_providers.dart';

/// Quién está reservando: sesión anónima o con Google. `null` = todavía sin sesión.
typedef Visitor = ({String uid, bool google, String name, String email});

final visitorProvider = StreamProvider.autoDispose<Visitor?>((ref) {
  // userChanges (no authStateChanges): vincular Google a la sesión anónima no cambia de usuario.
  return FirebaseAuth.instance.userChanges().map((u) {
    if (u == null) return null;
    final g = u.providerData.where((p) => p.providerId == 'google.com').firstOrNull;
    return (uid: u.uid, google: g != null, name: g?.displayName ?? u.displayName ?? '', email: g?.email ?? u.email ?? '');
  });
});

/// Nombre y celular guardados en `users/{uid}` para no pedirlos en cada reserva.
final visitorProfileProvider = StreamProvider.autoDispose<({String? name, String? phone})>((ref) {
  final uid = ref.watch(visitorProvider).value?.uid;
  if (uid == null) return Stream.value((name: null, phone: null));
  return db.doc('users/$uid').snapshots().map((s) {
    final d = s.data();
    return (name: d?['clientName'] as String?, phone: d?['clientPhone'] as String?);
  });
});

Future<void> saveVisitorProfile({required String name, required String phone}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  await db.doc('users/$uid').set({'clientName': name, 'clientPhone': phone}, SetOptions(merge: true));
}

/// Botón "Continuar con Google" del cliente. Llamar directamente desde el toque.
Future<void> continueWithGoogle() async {
  final auth = FirebaseAuth.instance;
  final user = auth.currentUser;
  if (user == null || !user.isAnonymous) {
    await signInWithGoogle();
    return;
  }
  try {
    // Vincular conserva el uid, y con él las citas ya reservadas.
    await user.linkWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
  } on FirebaseAuthException catch (e) {
    final credential = e.credential;
    if (e.code != 'credential-already-in-use' || credential == null) rethrow;
    await auth.signInWithCredential(credential);
  }
}
