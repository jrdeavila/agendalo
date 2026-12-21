import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../session.dart';

final clientsProvider = StreamProvider<List<Client>>((ref) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const []);
  return bizRef(bizId).collection('clients').snapshots().map((q) {
    final l = q.docs.map((d) => Client.fromMap(d.id, d.data())).toList();
    l.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return l;
  });
});

class ClientExists implements Exception {
  const ClientExists(this.name);
  final String name;
  @override
  String toString() => 'Ya existe un cliente con ese celular ($name).';
}

class ClientsRepo {
  ClientsRepo(this.bizId);
  final String bizId;

  CollectionReference<Map<String, dynamic>> get _col => bizRef(bizId).collection('clients');

  /// El id del cliente son los dígitos del celular: evita duplicados.
  static String idForPhone(String e164) => e164.replaceAll('+', '');

  Future<String> create({required String name, required String phone, String notes = ''}) async {
    final id = idForPhone(phone);
    final ref = _col.doc(id);
    final snap = await ref.get();
    if (snap.exists) throw ClientExists(snap.data()?['name'] as String? ?? '');
    await ref.set({
      'name': name,
      'phone': phone,
      'notes': notes,
      'preferences': '',
      'visitCount': 0,
      'totalSpent': 0,
      'rebookReminderSent': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return id;
  }

  Future<void> update(String id, Map<String, dynamic> data) => _col.doc(id).update(data);

  /// El negocio le escribió por WhatsApp para que vuelva.
  Future<void> markReminded(String id) => _col.doc(id).update({
        'rebookReminderSent': true,
        'rebookChannel': 'whatsapp',
        'rebookNotifiedAt': FieldValue.serverTimestamp(),
      });

  /// "Recordar en N días" desde la última visita (o desde hoy si no tiene).
  Future<void> setRebook(Client c, int days) {
    final base = c.lastVisitAt ?? DateTime.now();
    return _col.doc(c.id).update({
      'nextSuggestedAt': Timestamp.fromDate(base.add(Duration(days: days))),
      'preferredRebookDays': days,
      'rebookReminderSent': false,
      'rebookChannel': FieldValue.delete(),
    });
  }
}
