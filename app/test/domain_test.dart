import 'package:agendalo/core/format/dates.dart';
import 'package:agendalo/data/models/models.dart';
import 'package:agendalo/domain/checkout.dart';
import 'package:agendalo/domain/metrics.dart';
import 'package:agendalo/domain/rebook.dart';
import 'package:agendalo/domain/slots.dart';
import 'package:flutter_test/flutter_test.dart';

const b9to12 = TimeBlock(540, 720);
const b14to18 = TimeBlock(840, 1080);

StaffMember staff({Map<String, List<TimeBlock>>? weekly}) => StaffMember(
      id: 's1',
      name: 'Andrés Maestre',
      weekly: weekly ?? {for (final k in weekdayKeys) k: k == 'dom' ? const [] : const [b9to12, b14to18]},
    );

void main() {
  group('fechas en Colombia', () {
    test('dayKey usa UTC-5', () {
      expect(dayKey(DateTime.utc(2026, 12, 21, 4, 30)), '2026-12-20'); // 23:30 del 20 en Bogotá
      expect(dayKey(DateTime.utc(2026, 12, 21, 5, 0)), '2026-12-21');
    });
    test('textos', () {
      final i = bogotaInstant(2026, 12, 20, 14 * 60 + 30);
      expect(formatLongDate(i), 'Domingo 20 de diciembre de 2026');
      expect(formatHour(i), '2:30 p. m.');
      expect(minuteOfDay(i), 870);
      expect(weekdayIndex(i), 6);
      expect(relativeTime(i.add(const Duration(minutes: 25)), i), 'en 25 min');
      expect(formatDuration(75), '1 h 15 min');
    });
  });

  group('horarios libres', () {
    test('respeta bloques, ocupados y duración', () {
      final busy = [const BusyRange(staffId: 's1', start: 600, end: 645, apptId: 'a')]; // 10:00–10:45
      final free = freeStarts(blocks: const [b9to12], busy: busy, staffId: 's1', duration: 30);
      expect(free.first, 540);
      expect(free.contains(585), isFalse); // 9:45–10:15 choca
      expect(free.contains(570), isTrue); // 9:30–10:00 cabe justo
      expect(free.contains(600), isFalse);
      expect(free.contains(630), isFalse); // 10:30–11:00 choca con 10:45
      expect(free.contains(645), isTrue);
      expect(free.last, 690); // 11:30–12:00 cabe justo
    });
    test('ocupación de otro profesional no afecta', () {
      final busy = [const BusyRange(staffId: 's2', start: 540, end: 720, apptId: 'x')];
      expect(freeStarts(blocks: const [b9to12], busy: busy, staffId: 's1', duration: 60).length, 9);
    });
    test('no ofrece horas pasadas y permite reprogramar sobre sí misma', () {
      final busy = [const BusyRange(staffId: 's1', start: 540, end: 600, apptId: 'me')];
      final free = freeStarts(blocks: const [b9to12], busy: busy, staffId: 's1', duration: 60, notBefore: 560, ignoreApptId: 'me');
      expect(free.first, 570);
    });
    test('excepciones: cierre del negocio y horario especial del profesional', () {
      final s = staff();
      final closed = [const ScheduleException(id: 'n', date: '2026-12-25', label: 'Navidad')];
      expect(blocksForDay(s, '2026-12-25', closed), isEmpty);
      final special = [
        const ScheduleException(id: 'g', date: '2026-12-24', closed: true),
        const ScheduleException(id: 'p', date: '2026-12-24', staffId: 's1', closed: false, blocks: [TimeBlock(480, 840)]),
      ];
      expect(blocksForDay(s, '2026-12-24', special), [const TimeBlock(480, 840)]);
      expect(blocksForDay(s, '2026-12-21', const []), [b9to12, b14to18]); // lunes normal
      expect(blocksForDay(s, '2026-12-20', const []), isEmpty); // domingo
    });
    test('ocupación del día', () {
      final busy = [const BusyRange(staffId: 's1', start: 540, end: 630, apptId: 'a')];
      expect(occupancy(const [b9to12], busy), closeTo(.5, .001));
    });
  });

  group('volver a agendar', () {
    test('prioridad cliente > servicio > negocio > categoría', () {
      expect(rebookDaysFor(clientChoice: 7, serviceDays: 15, businessDays: 20, categoryDays: 30), 7);
      expect(rebookDaysFor(serviceDays: 15, businessDays: 20), 15);
      expect(rebookDaysFor(businessDays: 20, categoryDays: 30), 20);
      expect(rebookDaysFor(), 30);
    });
    test('vencido', () {
      final now = DateTime.utc(2026, 12, 20);
      expect(isDueForReminder(nextSuggestedAt: now.subtract(const Duration(days: 1)), reminderSent: false, channel: null, now: now), isTrue);
      expect(isDueForReminder(nextSuggestedAt: now.add(const Duration(days: 1)), reminderSent: false, channel: null, now: now), isFalse);
      expect(isDueForReminder(nextSuggestedAt: null, reminderSent: true, channel: 'whatsapp_pending', now: now), isTrue);
    });
  });

  test('cobro: servicios + extras de catálogo + extras libres', () {
    final t = computeTotals(
      services: const [Service(id: 'c', name: 'Corte', price: 25000, duration: 30)],
      addons: const [AddonLine(id: 'd', name: 'Diseño', price: 5000, extraMinutes: 10)],
      custom: const [ExtraLine('Cera', 3000), ExtraLine('vacío', 0)],
    );
    expect(t.total, 33000);
    expect(t.extras, 8000);
    expect(
      totalDuration(const [Service(id: 'c', name: 'Corte', price: 25000, duration: 30)],
          const [AddonLine(id: 'd', name: 'Diseño', price: 5000, extraMinutes: 10)]),
      40,
    );
  });

  group('métricas', () {
    test('serie diaria rellena días vacíos y agrupa por semana', () {
      final end = bogotaInstant(2026, 12, 20, 600);
      final series = dailySeries({'2026-12-19': const DailySummary(date: '2026-12-19', income: 100)}, end, 7);
      expect(series.length, 7);
      expect(series.first.date, '2026-12-14');
      expect(series[5].income, 100);
      final weeks = weeklyTotals(series);
      expect(weeks.single.$2, 100); // lun 14 → dom 20
    });
    test('variación e inasistencia', () {
      expect(pctChange(120, 100), closeTo(20, .001));
      expect(deltaLabel(-12.4, 'vs. ayer'), '-12 % vs. ayer');
      expect(noShowRate(const [DailySummary(date: 'x', appointments: 9, noShows: 1)]), closeTo(10, .001));
    });
  });
}
