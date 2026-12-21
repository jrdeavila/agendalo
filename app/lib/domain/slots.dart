import '../core/format/dates.dart';
import '../data/models/models.dart';

/// Rango ocupado en minutos del día (busySlots/{date}.slots).
class BusyRange {
  const BusyRange({required this.staffId, required this.start, required this.end, required this.apptId});
  final String staffId;
  final int start;
  final int end;
  final String apptId;

  factory BusyRange.fromMap(Map<String, dynamic> m) => BusyRange(
        staffId: m['staffId'] as String,
        start: (m['start'] as num).toInt(),
        end: (m['end'] as num).toInt(),
        apptId: m['apptId'] as String,
      );

  Map<String, dynamic> toMap() => {'staffId': staffId, 'start': start, 'end': end, 'apptId': apptId};

  bool overlaps(int s, int e) => s < end && e > start;
}

/// Bloques de atención de un profesional en un día, aplicando excepciones:
/// una excepción del profesional pesa más que una del negocio; "cerrado" vacía el día.
List<TimeBlock> blocksForDay(StaffMember staff, String dateKey, List<ScheduleException> exceptions) {
  ScheduleException? pick(bool Function(ScheduleException) f) {
    for (final e in exceptions) {
      if (e.date == dateKey && f(e)) return e;
    }
    return null;
  }

  final ex = pick((e) => e.staffId == staff.id) ?? pick((e) => e.staffId == null);
  if (ex != null) return ex.closed ? const [] : ex.blocks;
  final wd = weekdayIndex(parseDayKey(dateKey));
  return staff.weekly[weekdayKeys[wd]] ?? const [];
}

/// Horas de inicio libres (minutos del día) para una duración dada.
/// - Respeta los bloques de atención y lo ya ocupado.
/// - [notBefore]: no ofrecer horas pasadas (p. ej. minuto actual de hoy).
/// - [ignoreApptId]: al reprogramar, la cita no choca consigo misma.
List<int> freeStarts({
  required List<TimeBlock> blocks,
  required List<BusyRange> busy,
  required String staffId,
  required int duration,
  int step = 15,
  int? notBefore,
  String? ignoreApptId,
}) {
  if (duration <= 0) return const [];
  final mine = busy.where((b) => b.staffId == staffId && b.apptId != ignoreApptId).toList();
  final out = <int>[];
  for (final b in blocks) {
    // Alinear al primer múltiplo de `step` dentro del bloque.
    var s = b.start % step == 0 ? b.start : b.start + (step - b.start % step);
    for (; s + duration <= b.end; s += step) {
      if (notBefore != null && s < notBefore) continue;
      if (mine.any((r) => r.overlaps(s, s + duration))) continue;
      out.add(s);
    }
  }
  return out;
}

/// ¿Choca un rango con lo ocupado de ese profesional?
bool conflicts(List<BusyRange> busy, String staffId, int start, int end, {String? ignoreApptId}) =>
    busy.any((r) => r.staffId == staffId && r.apptId != ignoreApptId && r.overlaps(start, end));

/// Minutos disponibles vs. reservados → ocupación (0..1).
double occupancy(List<TimeBlock> blocks, List<BusyRange> busy) {
  final open = blocks.fold<int>(0, (t, b) => t + b.minutes);
  if (open == 0) return 0;
  var booked = 0;
  for (final r in busy) {
    for (final b in blocks) {
      final s = r.start > b.start ? r.start : b.start;
      final e = r.end < b.end ? r.end : b.end;
      if (e > s) booked += e - s;
    }
  }
  return (booked / open).clamp(0, 1).toDouble();
}
