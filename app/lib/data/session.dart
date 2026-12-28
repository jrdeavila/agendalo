import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/models.dart';

FirebaseFirestore get db => FirebaseFirestore.instance;
DocumentReference<Map<String, dynamic>> bizRef(String bizId) => db.doc('businesses/$bizId');

final authStateProvider = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());

/// platformAdmins/{uid} existe solo para el super-admin (se crea desde la consola).
final isPlatformAdminProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(false);
  return db.doc('platformAdmins/${user.uid}').snapshots().map((s) => s.exists);
});

/// users/{uid}: perfil con `defaultBizId`.
final userProfileProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return db.doc('users/${user.uid}').snapshots().map((s) => s.data());
});

final currentBizIdProvider = Provider<String?>(
  (ref) => ref.watch(userProfileProvider).value?['defaultBizId'] as String?,
);

final businessProvider = StreamProvider<Business?>((ref) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(null);
  return bizRef(bizId).snapshots().map((s) => s.exists ? Business.fromMap(s.id, s.data()!) : null);
});

class Membership {
  const Membership({required this.role, this.staffId, this.name = ''});
  final String role;
  final String? staffId;
  final String name;
  bool get isOwner => role == 'owner';
}

/// members/{uid} del negocio actual: define el menú por rol.
final membershipProvider = StreamProvider<Membership?>((ref) {
  final user = ref.watch(authStateProvider).value;
  final bizId = ref.watch(currentBizIdProvider);
  if (user == null || bizId == null) return Stream.value(null);
  return bizRef(bizId).collection('members').doc(user.uid).snapshots().map((s) {
    final d = s.data();
    if (d == null) return null;
    return Membership(role: d['role'] as String? ?? 'staff', staffId: d['staffId'] as String?, name: d['name'] as String? ?? '');
  });
});

/// Requiere negocio: lanza si no hay (para usar dentro de acciones).
String requireBiz(WidgetRef ref) {
  final id = ref.read(currentBizIdProvider);
  if (id == null) throw StateError('No hay un negocio seleccionado');
  return id;
}
