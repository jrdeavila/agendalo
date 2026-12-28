import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../domain/checkout.dart';
import '../../domain/rebook.dart';
import '../../domain/slots.dart';
import '../models/models.dart';
import '../session.dart';
import 'clients_repo.dart';

typedef DayRange = (DateTime start, DateTime end);

/// Citas cuyo inicio cae en [start, end).
final appointmentsInRangeProvider = StreamProvider.family<List<Appointment>, DayRange>((ref, range) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const []);
  return bizRef(bizId)
      .collection('appointments')
      .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(range.$1))
      .where('start', isLessThan: Timestamp.fromDate(range.$2))
      .orderBy('start')
      .snapshots()
      .map((q) => q.docs.map((d) => Appointment.fromMap(d.id, d.data())).toList());
});

DayRange dayRangeOf(DateTime anyInstant, {int days = 1}) {
  final s = bogotaMidnight(anyInstant);
  return (s, s.add(Duration(days: days)));
}

/// Citas de hoy (día de Colombia).
final todayAppointmentsProvider = Provider<AsyncValue<List<Appointment>>>(
  (ref) => ref.watch(appointmentsInRangeProvider(dayRangeOf(DateTime.now()))),
);

/// Historial de un cliente (más recientes primero).
final clientHistoryProvider = StreamProvider.family<List<Appointment>, String>((ref, clientId) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const []);
  return bizRef(bizId)
      .collection('appointments')
      .where('clientId', isEqualTo: clientId)
      .orderBy('start', descending: true)
      .limit(30)
      .snapshots()
      .map((q) => q.docs.map((d) => Appointment.fromMap(d.id, d.data())).toList());
});

/// busySlots/{date} en vivo (agenda y formularios de horario).
final busySlotsProvider = StreamProvider.family<List<BusyRange>, String>((ref, dateKey) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const []);
  return bizRef(bizId).collection('busySlots').doc(dateKey).snapshots().map((s) {
    final slots = (s.data()?['slots'] as List?) ?? const [];
    return slots.map((e) => BusyRange.fromMap(Map<String, dynamic>.from(e as Map))).toList();
  });
});

class SlotTaken implements Exception {
  @override
  String toString() => 'Ese horario acaba de ocuparse. Elige otro.';
}

class AppointmentsRepo {
  AppointmentsRepo(this.bizId);
  final String bizId;

  DocumentReference<Map<String, dynamic>> get _biz => bizRef(bizId);
  DocumentReference<Map<String, dynamic>> _busy(String dateKey) => _biz.collection('busySlots').doc(dateKey);
  DocumentReference<Map<String, dynamic>> _summary(String dateKey) => _biz.collection('dailySummaries').doc(dateKey);

  static Map<String, dynamic> rangeOf(Appointment a) =>
      BusyRange(staffId: a.staffId, start: minuteOfDay(a.start), end: minuteOfDay(a.start) + a.minutes, apptId: a.id)
          .toMap();

  /// Crea una cita desde el panel (confirmada). Transacción: valida que el horario siga libre.
  Future<String> create({
    required String clientName,
    required String clientPhone,
    required StaffMember staff,
    required List<Service> services,
    required List<AddonLine> addons,
    required DateTime start,
    String notes = '',
  }) async {
    final duration = totalDuration(services, addons);
    final end = start.add(Duration(minutes: duration));
    final dateKey = dayKey(start);
    final apptRef = _biz.collection('appointments').doc();
    final clientId = ClientsRepo.idForPhone(clientPhone);
    final clientRef = _biz.collection('clients').doc(clientId);
    final totals = computeTotals(services: services, addons: addons, custom: const []);
    final range = BusyRange(staffId: staff.id, start: minuteOfDay(start), end: minuteOfDay(start) + duration, apptId: apptRef.id);

    await db.runTransaction((tx) async {
      final busySnap = await tx.get(_busy(dateKey));
      final clientSnap = await tx.get(clientRef);
      final busy = ((busySnap.data()?['slots'] as List?) ?? const [])
          .map((e) => BusyRange.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (conflicts(busy, staff.id, range.start, range.end)) throw SlotTaken();

      if (!clientSnap.exists) {
        tx.set(clientRef, {
          'name': clientName,
          'phone': clientPhone,
          'notes': '',
          'preferences': '',
          'visitCount': 0,
          'totalSpent': 0,
          'rebookReminderSent': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      tx.set(apptRef, {
        'clientId': clientId,
        'clientName': clientName,
        'clientPhone': clientPhone,
        'staffId': staff.id,
        'staffName': staff.firstName,
        'serviceIds': services.map((s) => s.id).toList(),
        'serviceNames': services.map((s) => s.name).toList(),
        'addons': addons.map((a) => a.toMap()).toList(),
        'customExtras': const [],
        'total': totals.total,
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
        'status': 'confirmada',
        'source': 'panel',
        'notes': notes,
        'reminder24hSent': false,
        'reminder2hSent': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(_busy(dateKey), {
        'date': dateKey,
        'slots': FieldValue.arrayUnion([range.toMap()]),
      }, SetOptions(merge: true));
    });
    return apptRef.id;
  }

  /// Confirma una reserva online y registra/actualiza al cliente.
  Future<void> confirm(Appointment a) async {
    final batch = db.batch()
      ..update(_biz.collection('appointments').doc(a.id), {'status': 'confirmada'})
      ..set(_biz.collection('clients').doc(a.clientId.isEmpty ? ClientsRepo.idForPhone(a.clientPhone) : a.clientId),
          {'name': a.clientName, 'phone': a.clientPhone}, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> markWhatsAppReminded(String apptId) =>
      _biz.collection('appointments').doc(apptId).update({'whatsappReminderAt': FieldValue.serverTimestamp()});

  /// Cancela y libera el horario.
  Future<void> cancel(Appointment a) async {
    final batch = db.batch()
      ..update(_biz.collection('appointments').doc(a.id), {
        'status': 'cancelada',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': 'negocio',
      })
      ..set(_busy(dayKey(a.start)), {
        'slots': FieldValue.arrayRemove([rangeOf(a)]),
      }, SetOptions(merge: true));
    await batch.commit();
  }

  /// No asistió: cuenta en el resumen del día y en el cliente.
  Future<void> markNoShow(Appointment a) async {
    final batch = db.batch()
      ..update(_biz.collection('appointments').doc(a.id), {'status': 'no_asistio'})
      ..set(_summary(dayKey(a.start)), {
        'income': FieldValue.increment(0),
        'appointments': FieldValue.increment(0),
        'noShows': FieldValue.increment(1),
      }, SetOptions(merge: true));
    if (a.clientId.isNotEmpty) {
      batch.set(_biz.collection('clients').doc(a.clientId), {'noShows': FieldValue.increment(1)}, SetOptions(merge: true));
    }
    await batch.commit();
  }

  /// Mueve la cita a otro horario/profesional validando el nuevo rango.
  Future<void> reschedule(Appointment a, {required DateTime newStart, required StaffMember staff}) async {
    final newEnd = newStart.add(Duration(minutes: a.minutes));
    final oldKey = dayKey(a.start), newKey = dayKey(newStart);
    final newRange = BusyRange(
      staffId: staff.id,
      start: minuteOfDay(newStart),
      end: minuteOfDay(newStart) + a.minutes,
      apptId: a.id,
    );
    await db.runTransaction((tx) async {
      final snap = await tx.get(_busy(newKey));
      final busy = ((snap.data()?['slots'] as List?) ?? const [])
          .map((e) => BusyRange.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (conflicts(busy, staff.id, newRange.start, newRange.end, ignoreApptId: a.id)) throw SlotTaken();
      tx.update(_biz.collection('appointments').doc(a.id), {
        'start': Timestamp.fromDate(newStart),
        'end': Timestamp.fromDate(newEnd),
        'staffId': staff.id,
        'staffName': staff.firstName,
        'reminder24hSent': false,
        'reminder2hSent': false,
        // La hora cambió: hay que volver a avisar.
        'reminder24hPush': FieldValue.delete(),
        'reminder2hPush': FieldValue.delete(),
        'whatsappReminderAt': FieldValue.delete(),
      });
      if (oldKey == newKey) {
        final kept = busy.where((r) => r.apptId != a.id).map((r) => r.toMap()).toList();
        tx.set(_busy(newKey), {'date': newKey, 'slots': [...kept, newRange.toMap()]}, SetOptions(merge: true));
      } else {
        tx.set(_busy(oldKey), {'slots': FieldValue.arrayRemove([rangeOf(a)])}, SetOptions(merge: true));
        tx.set(_busy(newKey), {'date': newKey, 'slots': FieldValue.arrayUnion([newRange.toMap()])}, SetOptions(merge: true));
      }
    });
  }

  /// Cobro: un batch actualiza la cita, el resumen del día, el cliente y su próxima sugerencia.
  Future<void> checkout({
    required Appointment a,
    required List<Service> services,
    required List<AddonLine> addons,
    required List<ExtraLine> custom,
    required String method,
    required int rebookDays,
    int? clientChoiceDays,
  }) async {
    final totals = computeTotals(services: services, addons: addons, custom: custom);
    final dk = dayKey(a.start);
    final clientId = a.clientId.isEmpty ? ClientsRepo.idForPhone(a.clientPhone) : a.clientId;
    final next = nextSuggestedAt(a.start, rebookDays);
    final firstService = services.isEmpty ? null : services.first;

    final batch = db.batch()
      ..update(_biz.collection('appointments').doc(a.id), {
        'status': 'completada',
        'clientId': clientId,
        'serviceIds': services.map((s) => s.id).toList(),
        'serviceNames': services.map((s) => s.name).toList(),
        'addons': addons.map((x) => x.toMap()).toList(),
        'customExtras': custom.where((e) => e.price > 0).map((e) => e.toMap()).toList(),
        'total': totals.total,
        'payment': {'method': method, 'amount': totals.total},
        'completedAt': FieldValue.serverTimestamp(),
      })
      ..set(_summary(dk), {
        'income': FieldValue.increment(totals.total),
        'appointments': FieldValue.increment(1),
        'extras': FieldValue.increment(totals.extras),
        'byMethod': {method: FieldValue.increment(totals.total)},
        'byStaff': {a.staffId: FieldValue.increment(totals.total)},
        'byService': {for (final s in services) s.id: FieldValue.increment(s.price)},
      }, SetOptions(merge: true))
      ..set(_biz.collection('clients').doc(clientId), {
        'name': a.clientName,
        'phone': a.clientPhone,
        'lastVisitAt': Timestamp.fromDate(a.start),
        'nextSuggestedAt': Timestamp.fromDate(next),
        'visitCount': FieldValue.increment(1),
        'totalSpent': FieldValue.increment(totals.total),
        'rebookReminderSent': false,
        'rebookChannel': FieldValue.delete(),
        'lastServiceId': firstService?.id,
        'lastServiceName': firstService?.name,
        'preferredRebookDays': ?clientChoiceDays,
      }, SetOptions(merge: true));
    await batch.commit();
  }
}
