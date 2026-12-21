import '../core/format/dates.dart';
import '../data/models/models.dart';

/// Variación porcentual (actual vs. base). Sin base → 0.
double pctChange(num current, num base) => base == 0 ? 0 : (current / base * 100 - 100).toDouble();

/// "+12 % vs. promedio de 30 días"
String deltaLabel(double pct, String vs) => '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)} % $vs';

/// Serie diaria continua de [days] días que termina en [end] (incluido), rellenando días sin datos.
List<DailySummary> dailySeries(Map<String, DailySummary> byDate, DateTime end, int days) {
  final last = bogotaMidnight(end);
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final k = dayKey(last.subtract(Duration(days: i)));
        return byDate[k] ?? DailySummary(date: k);
      }(),
  ];
}

/// Agrupa una serie diaria en semanas (lunes a domingo) → (etiqueta "14 dic", total).
List<(String, int)> weeklyTotals(List<DailySummary> series) {
  final out = <(String, int)>[];
  String? label;
  var sum = 0;
  for (final d in series) {
    final day = parseDayKey(d.date);
    if (label == null || weekdayIndex(day) == 0) {
      if (label != null) out.add((label, sum));
      label = formatShortDate(day);
      sum = 0;
    }
    sum += d.income;
  }
  if (label != null) out.add((label, sum));
  return out;
}

/// Suma mapas (byMethod/byStaff/byService) de varios días.
Map<String, num> sumMaps(Iterable<Map<String, num>> maps) {
  final out = <String, num>{};
  for (final m in maps) {
    m.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
  }
  return out;
}

/// Tasa de inasistencia del periodo (%).
double noShowRate(Iterable<DailySummary> days) {
  final ns = days.fold<int>(0, (t, d) => t + d.noShows);
  final total = days.fold<int>(0, (t, d) => t + d.appointments) + ns;
  return total == 0 ? 0 : ns / total * 100;
}
