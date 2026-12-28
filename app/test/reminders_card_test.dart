import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/data/models/models.dart';
import 'package:agendalo/data/session.dart';
import 'package:agendalo/features/reminders/upcoming_reminders_card.dart';
import 'package:agendalo/features/shared_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  testWidgets('muestra a quién le llegó el push y a quién escribir', (tester) async {
    Appointment appt(String name, {String? push, int hours = 5, ApptStatus status = ApptStatus.confirmada}) {
      final start = DateTime.now().add(Duration(hours: hours));
      return Appointment(
        id: name, clientId: name, clientName: name, clientPhone: '+573001234567', staffId: 's1', staffName: 'Kevin',
        serviceIds: const ['corte'], serviceNames: const ['Corte'], start: start,
        end: start.add(const Duration(minutes: 30)), status: status, reminder24hPush: push,
      );
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [
        businessProvider.overrideWith((ref) => Stream.value(null)),
        upcomingWeekProvider.overrideWithValue(AsyncData([
          appt('Ana Daza', push: 'enviado'),
          appt('Luis Oñate', push: 'sin_push'),
          appt('Lejana Cita', hours: 72),
          appt('Ya Cancelada', status: ApptStatus.cancelada),
        ])),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: UpcomingRemindersCard())),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Push enviado'), findsOneWidget);
    expect(find.text('Sin push'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNWidgets(2));
    expect(find.text('Lejana Cita'), findsNothing);
    expect(find.text('Ya Cancelada'), findsNothing);
  });
}
