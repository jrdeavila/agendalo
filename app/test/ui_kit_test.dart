import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/core/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: child));

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  testWidgets('CountUp termina en el valor formateado en COP', (tester) async {
    await tester.pumpWidget(_wrap(const CountUp(485000, format: CountFormat.cop)));
    await tester.pumpAndSettle();
    expect(find.text(r'$ 485.000'), findsOneWidget);
  });

  testWidgets('StatusChip muestra el texto', (tester) async {
    await tester.pumpWidget(_wrap(const StatusChip('Confirmada', tone: Tone.info)));
    expect(find.text('Confirmada'), findsOneWidget);
  });

  testWidgets('AsyncValueView cubre carga, vacío, error y datos', (tester) async {
    Widget view(AsyncValue<List<int>> v) => _wrap(AsyncValueView<List<int>>(
          value: v,
          isEmpty: (l) => l.isEmpty,
          empty: const Text('vacío'),
          loading: const Text('cargando'),
          onRetry: () {},
          data: (l) => Text('datos ${l.length}'),
        ));

    await tester.pumpWidget(view(const AsyncLoading()));
    expect(find.text('cargando'), findsOneWidget);

    await tester.pumpWidget(view(const AsyncData([])));
    expect(find.text('vacío'), findsOneWidget);

    await tester.pumpWidget(view(const AsyncData([1, 2])));
    expect(find.text('datos 2'), findsOneWidget);

    await tester.pumpWidget(view(AsyncError('falló', StackTrace.empty)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
