import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../models/models.dart';
import '../session.dart';

/// Resúmenes diarios de los últimos 70 días (gráficas, KPIs y caja), por clave de día.
/// Un documento por día: ~70 lecturas en vez de cientos de citas.
final summariesProvider = StreamProvider<Map<String, DailySummary>>((ref) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const {});
  final from = dayKey(DateTime.now().subtract(const Duration(days: 70)));
  return bizRef(bizId)
      .collection('dailySummaries')
      .where(FieldPath.documentId, isGreaterThanOrEqualTo: from)
      .snapshots()
      .map((q) => {for (final d in q.docs) d.id: DailySummary.fromMap(d.id, d.data())});
});
