import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/data/models/models.dart';
import 'package:agendalo/features/booking/booking_repo.dart';
import 'package:agendalo/features/booking/my_appointments_screen.dart';
import 'package:agendalo/features/booking/visitor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  testWidgets('sin sesión ofrece Google y reservar', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        bookingBusinessProvider.overrideWith(
            (ref, slug) => Stream.value(const Business(id: 'b', name: 'El Mono', slug: 'el-mono', status: 'active'))),
        visitorProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: const MyAppointmentsScreen(slug: 'el-mono')),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('El Mono'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.text('Reservar cita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
