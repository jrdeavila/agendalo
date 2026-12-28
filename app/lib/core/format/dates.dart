/// Colombia está en UTC-5 todo el año (sin horario de verano): conversión fija.
const _cotOffset = Duration(hours: 5);

DateTime toBogota(DateTime instant) => instant.toUtc().subtract(_cotOffset);

/// Rango [inicio, fin) del día de Colombia que contiene [now], en instantes UTC.
(DateTime, DateTime) bogotaDayRange(DateTime now) {
  final local = toBogota(now);
  final start = DateTime.utc(local.year, local.month, local.day).add(_cotOffset);
  return (start, start.add(const Duration(days: 1)));
}

/// 14:30 UTC-5 → "2:30 p. m."
String formatHour(DateTime instant) {
  final t = toBogota(instant);
  final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final mm = t.minute.toString().padLeft(2, '0');
  return '$h12:$mm ${t.hour < 12 ? 'a. m.' : 'p. m.'}';
}

String greetingFor(DateTime now) {
  final h = toBogota(now).hour;
  if (h < 12) return 'Buenos días';
  if (h < 18) return 'Buenas tardes';
  return 'Buenas noches';
}

/// Clave de día en Colombia: "2026-12-20".
String dayKey(DateTime instant) {
  final t = toBogota(instant);
  return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

/// Instante UTC para una fecha/hora local de Colombia.
DateTime bogotaInstant(int year, int month, int day, [int minuteOfDay = 0]) =>
    DateTime.utc(year, month, day).add(_cotOffset).add(Duration(minutes: minuteOfDay));

/// Medianoche (Colombia) del día de [instant], como instante UTC.
DateTime bogotaMidnight(DateTime instant) {
  final t = toBogota(instant);
  return bogotaInstant(t.year, t.month, t.day);
}

DateTime parseDayKey(String key) {
  final p = key.split('-').map(int.parse).toList();
  return bogotaInstant(p[0], p[1], p[2]);
}

int minuteOfDay(DateTime instant) {
  final t = toBogota(instant);
  return t.hour * 60 + t.minute;
}

/// 0 = lunes … 6 = domingo (en Colombia).
int weekdayIndex(DateTime instant) => toBogota(instant).weekday - 1;

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const _days = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// 1 → "Enero"
String monthName(int month) => _cap(_months[month - 1]);

/// "Domingo 20 de diciembre de 2026"
String formatLongDate(DateTime instant) {
  final t = toBogota(instant);
  return '${_cap(_days[t.weekday - 1])} ${t.day} de ${_months[t.month - 1]} de ${t.year}';
}

/// "20 dic"
String formatShortDate(DateTime instant) {
  final t = toBogota(instant);
  return '${t.day} ${_months[t.month - 1].substring(0, 3)}';
}

/// "lun 21"
String formatWeekdayShort(DateTime instant) {
  final t = toBogota(instant);
  return '${_days[t.weekday - 1].substring(0, 3)} ${t.day}';
}

/// "Lunes 21 de diciembre"
String formatDayTitle(DateTime instant) {
  final t = toBogota(instant);
  return '${_cap(_days[t.weekday - 1])} ${t.day} de ${_months[t.month - 1]}';
}

/// "en 25 min", "en 2 h", "hace 10 min", "ahora"
String relativeTime(DateTime target, DateTime now) {
  final d = target.difference(now);
  final m = d.inMinutes.abs();
  final txt = m < 1 ? '' : (m < 60 ? '$m min' : (m < 60 * 24 ? '${(m / 60).round()} h' : '${(m / 1440).round()} d'));
  if (txt.isEmpty) return 'ahora';
  return d.isNegative ? 'hace $txt' : 'en $txt';
}

/// "1 h 15 min" / "45 min"
String formatDuration(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}
