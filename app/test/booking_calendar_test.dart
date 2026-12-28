import 'package:agendalo/core/format/dates.dart';
import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/features/booking/booking_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  testWidgets('un toque elige un día abierto; los cerrados no responden', (tester) async {
    // Del lunes 28 de diciembre de 2026 al domingo 10 de enero de 2027.
    final days = [for (var i = 0; i < 14; i++) bogotaInstant(2026, 12, 28 + i)];
    final picked = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: BookingCalendar(days: days, openKeys: const {'2026-12-29', '2027-01-02'}, selected: '2026-12-29', onSelect: picked.add),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Diciembre 2026 – enero 2027'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-2027-01-02')));
    await tester.tap(find.byKey(const ValueKey('day-2026-12-30')));
    expect(picked, ['2027-01-02']);
    expect(tester.takeException(), isNull);
  });
}
