import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../core/pwa/pwa.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart' show SlotTaken;
import '../../data/repos/clients_repo.dart';
import '../../data/session.dart';
import '../../domain/checkout.dart';
import '../../domain/slots.dart';

/// Lecturas y escritura de la reserva pública. A diferencia del panel, el negocio
/// sale del link (`slugs/{slug}`) y no de la sesión.
final bookingBusinessProvider = StreamProvider.autoDispose.family<Business?, String>((ref, slug) async* {
  final bizId = (await db.doc('slugs/$slug').get()).data()?['bizId'] as String?;
  if (bizId == null) {
    yield null;
    return;
  }
  yield* bizRef(bizId).snapshots().map((s) => s.exists ? Business.fromMap(s.id, s.data()!) : null);
});

typedef BookingCatalog = ({
  List<Service> services,
  List<Addon> addons,
  List<StaffMember> staff,
  List<ScheduleException> exceptions,
});

final bookingCatalogProvider = FutureProvider.autoDispose.family<BookingCatalog, String>((ref, bizId) async {
  final biz = bizRef(bizId);
  final (services, addons, staff, exceptions) = await (
    biz.collection('services').get(),
    biz.collection('addons').get(),
    biz.collection('staff').get(),
    biz.collection('scheduleExceptions').get(),
  ).wait;
  return (
    services: [for (final d in services.docs) Service.fromMap(d.id, d.data())]
        .where((s) => s.active)
        .toList()
      ..sort((a, b) => a.price.compareTo(b.price)),
    addons: [for (final d in addons.docs) Addon.fromMap(d.id, d.data())].where((a) => a.active).toList()
      ..sort((a, b) => a.name.compareTo(b.name)),
    staff: [for (final d in staff.docs) StaffMember.fromMap(d.id, d.data())].where((s) => s.active).toList(),
    exceptions: [for (final d in exceptions.docs) ScheduleException.fromMap(d.id, d.data())],
  );
});

List<BusyRange> _ranges(List<dynamic> raw) =>
    [for (final e in raw) BusyRange.fromMap(Map<String, dynamic>.from(e as Map))];

final bookingBusyProvider =
    StreamProvider.autoDispose.family<List<BusyRange>, (String, String)>((ref, key) {
  return bizRef(key.$1)
      .collection('busySlots')
      .doc(key.$2)
      .snapshots()
      .map((s) => _ranges((s.data()?['slots'] as List?) ?? const []));
});

/// Citas de un cliente en un negocio (las reglas solo le dejan ver las suyas).
final myAppointmentsProvider = StreamProvider.autoDispose.family<List<Appointment>, (String, String)>((ref, key) {
  return bizRef(key.$1)
      .collection('appointments')
      .where('clientUid', isEqualTo: key.$2)
      .orderBy('start', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => [for (final d in s.docs) Appointment.fromMap(d.id, d.data())]);
});

/// Guarda dónde avisarle a este cliente sobre las citas de este negocio.
Future<void> savePushSubscription(String bizId, PushSubscription sub) async {
  await bizRef(bizId).collection('pushSubs').doc(sub.id).set({
    'uid': FirebaseAuth.instance.currentUser!.uid,
    'endpoint': sub.endpoint,
    'p256dh': sub.p256dh,
    'auth': sub.auth,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

/// Crea la cita "pendiente". El cliente no necesita cuenta: si no entró con Google usa una sesión anónima.
/// La forma de cada escritura la exige firestore.rules (isValidOnlineBooking y busySlots).
Future<void> createOnlineBooking({
  required String bizId,
  required StaffMember staff,
  required List<Service> services,
  required List<AddonLine> addons,
  required DateTime start,
  required String clientName,
  required String clientPhone,
}) async {
  final auth = FirebaseAuth.instance;
  final uid = (auth.currentUser ?? (await auth.signInAnonymously()).user!).uid;
  final biz = bizRef(bizId);
  final appt = biz.collection('appointments').doc();
  final duration = totalDuration(services, addons);
  final dateKey = dayKey(start);
  final busyRef = biz.collection('busySlots').doc(dateKey);
  final range = BusyRange(staffId: staff.id, start: minuteOfDay(start), end: minuteOfDay(start) + duration, apptId: appt.id);

  await db.runTransaction((tx) async {
    final snap = await tx.get(busyRef);
    final raw = (snap.data()?['slots'] as List?) ?? const [];
    if (conflicts(_ranges(raw), staff.id, range.start, range.end)) throw SlotTaken();

    tx.set(biz.collection('bookingLocks').doc(uid), {'lastBookingAt': FieldValue.serverTimestamp()});
    tx.set(appt, {
      'clientUid': uid,
      'clientId': ClientsRepo.idForPhone(clientPhone),
      'clientName': clientName,
      'clientPhone': clientPhone,
      'staffId': staff.id,
      'staffName': staff.firstName,
      'serviceIds': [for (final s in services) s.id],
      'serviceNames': [for (final s in services) s.name],
      'addons': [for (final a in addons) a.toMap()],
      'customExtras': const [],
      'total': computeTotals(services: services, addons: addons, custom: const []).total,
      'start': Timestamp.fromDate(start),
      'end': Timestamp.fromDate(start.add(Duration(minutes: duration))),
      'status': 'pendiente',
      'source': 'online',
      'notes': '',
      'reminder24hSent': false,
      'reminder2hSent': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final slots = [...raw, range.toMap()];
    if (snap.exists) {
      tx.update(busyRef, {'slots': slots});
    } else {
      tx.set(busyRef, {'date': dateKey, 'slots': slots});
    }
  });
}
