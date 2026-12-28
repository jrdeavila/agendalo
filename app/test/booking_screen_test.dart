import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/data/models/models.dart';
import 'package:agendalo/domain/slots.dart';
import 'package:agendalo/features/booking/booking_calendar.dart';
import 'package:agendalo/features/booking/booking_repo.dart';
import 'package:agendalo/features/booking/booking_screen.dart';
import 'package:agendalo/features/booking/visitor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  testWidgets('reserva por pasos con adicionales', (tester) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const block = [TimeBlock(8 * 60, 20 * 60)];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        visitorProvider.overrideWith((ref) => Stream.value((uid: 'u1', google: true, name: 'Ana Daza', email: 'ana@demo.co'))),
        visitorProfileProvider.overrideWith((ref) => Stream.value((name: null, phone: '+573001234567'))),
        bookingBusinessProvider.overrideWith(
            (ref, slug) => Stream.value(const Business(id: 'b', name: 'El Mono', slug: 'el-mono', status: 'active'))),
        bookingCatalogProvider.overrideWith((ref, id) async => (
              services: const [Service(id: 'corte', name: 'Corte', price: 25000, duration: 30)],
              addons: const [Addon(id: 'diseno', name: 'Diseño', price: 5000, extraMinutes: 10)],
              staff: [
                StaffMember(id: 's1', name: 'Kevin Ospino', serviceIds: const ['corte'], weekly: {for (final d in weekdayKeys) d: block}),
              ],
              exceptions: const <ScheduleException>[],
            )),
        bookingBusyProvider.overrideWith((ref, key) => Stream.value(const <BusyRange>[])),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: const BookingScreen(slug: 'el-mono')),
    ));

    // Hay brillos que se repiten: no se puede usar pumpAndSettle.
    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await settle();
    }

    await settle();
    expect(find.text('Diseño'), findsNothing);
    await tap('Corte');
    await tap('Diseño');
    expect(find.text(r'40 min · $ 30.000'), findsOneWidget);
    await tap('Continuar');
    expect(find.text('¿Con quién?'), findsOneWidget);
    await tap('Continuar');
    expect(find.byType(BookingCalendar), findsOneWidget);
    // Mañana: así la prueba no depende de la hora a la que corra.
    final open = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('day-'));
    final today = DateTime.now().toUtc().subtract(const Duration(hours: 5)).weekday;
    await tester.tap(open.at(today));
    await settle();
    await tap('9:00 a. m.');
    await tap('Continuar');
    expect(find.text('Tus datos'), findsOneWidget);
    expect(find.text('Corte + Diseño'), findsOneWidget);
    // Nombre de Google y celular guardado, sin escribirlos.
    expect(find.text('Ana Daza'), findsOneWidget);
    expect(find.textContaining('300'), findsWidgets);
    expect(find.text('Entraste como ana@demo.co'), findsOneWidget);
    // Volver y avanzar sin esperar la transición no debe duplicar claves.
    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(milliseconds: 50));
    await tap('Continuar');
    expect(tester.takeException(), isNull);
  });
}
