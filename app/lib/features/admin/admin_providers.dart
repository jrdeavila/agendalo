import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/models.dart';
import '../../data/session.dart';

/// Negocio visto desde la plataforma (incluye la fecha de registro).
typedef AdminBusiness = ({Business biz, DateTime? createdAt});

final adminBusinessesProvider = StreamProvider.autoDispose<List<AdminBusiness>>((ref) {
  return db.collection('businesses').snapshots().map((s) {
    final list = [
      for (final d in s.docs)
        (biz: Business.fromMap(d.id, d.data()), createdAt: (d.data()['createdAt'] as Timestamp?)?.toDate()),
    ];
    // Los más recientes primero.
    list.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return list;
  });
});

/// Dueño del negocio (nombre y correo), desde members.
final adminOwnerProvider = FutureProvider.autoDispose.family<({String name, String email})?, String>((ref, bizId) async {
  final s = await bizRef(bizId).collection('members').where('role', isEqualTo: 'owner').limit(1).get();
  if (s.docs.isEmpty) return null;
  final d = s.docs.first.data();
  return (name: d['name'] as String? ?? '', email: d['email'] as String? ?? '');
});

/// Solo el super-admin puede cambiar `status` (ver firestore.rules).
Future<void> setBusinessStatus(String bizId, String status) => bizRef(bizId).update({'status': status});
