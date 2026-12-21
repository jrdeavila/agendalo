import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format/dates.dart';
import '../data/models/models.dart';
import '../data/repos/appointments_repo.dart';
import '../data/repos/catalog_repo.dart';
import '../data/repos/clients_repo.dart';
import '../domain/rebook.dart';
import '../domain/slots.dart';

/// Clientes a los que hoy toca recordarles volver.
final dueClientsProvider = Provider<List<Client>>((ref) {
  final now = DateTime.now();
  final list = ref.watch(clientsProvider).value ?? const [];
  return list
      .where((c) => isDueForReminder(
            nextSuggestedAt: c.nextSuggestedAt,
            reminderSent: c.rebookReminderSent,
            channel: c.rebookChannel,
            now: now,
          ))
      .toList()
    ..sort((a, b) => (a.nextSuggestedAt ?? now).compareTo(b.nextSuggestedAt ?? now));
});

/// Ocupación de hoy (0..1) sumando a todo el equipo activo.
final todayOccupancyProvider = Provider<double>((ref) {
  final dk = dayKey(DateTime.now());
  final staff = (ref.watch(staffProvider).value ?? const []).where((s) => s.active);
  final exceptions = ref.watch(exceptionsProvider).value ?? const [];
  final busy = ref.watch(busySlotsProvider(dk)).value ?? const [];
  var open = 0.0, booked = 0.0;
  for (final s in staff) {
    final blocks = blocksForDay(s, dk, exceptions);
    final mins = blocks.fold<int>(0, (t, b) => t + b.minutes);
    open += mins;
    booked += occupancy(blocks, busy.where((r) => r.staffId == s.id).toList()) * mins;
  }
  return open == 0 ? 0 : booked / open;
});

/// Citas de los próximos 7 días (para próximas citas y recordatorios).
final upcomingWeekProvider = Provider<AsyncValue<List<Appointment>>>(
  (ref) => ref.watch(appointmentsInRangeProvider(dayRangeOf(DateTime.now(), days: 7))),
);

/// Citas de los últimos 7 días (últimos cobros).
final lastWeekProvider = Provider<AsyncValue<List<Appointment>>>((ref) {
  final from = DateTime.now().subtract(const Duration(days: 6));
  return ref.watch(appointmentsInRangeProvider(dayRangeOf(from, days: 7)));
});
