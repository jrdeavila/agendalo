import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/data/models/models.dart';
import 'package:agendalo/features/booking/notification_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePush extends PushApi {
  _FakePush({this.answer = 'granted', this.ios = false, this.android = false});
  final bool android;
  @override
  bool get isAndroid => android;
  final String answer;
  final bool ios;
  String state = 'default';

  @override
  String get permission => state;
  @override
  bool get iosWithoutApp => ios;
  @override
  Future<bool> isSubscribed(String slug) async => false;
  @override
  Future<void> enable(Business business) async {
    state = answer;
    if (answer != 'granted') throw StateError('denied');
  }
}

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  Future<void> pump(WidgetTester tester, PushApi api) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [pushApiProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const Scaffold(body: NotificationPrompt(business: Business(id: 'b', name: 'El Mono', slug: 'el-mono'))),
      ),
    ));
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> accept(WidgetTester tester) async {
    await tester.tap(find.text('Sí, avísame'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('explica antes de pedir permiso y confirma al activar', (tester) async {
    await pump(tester, _FakePush());
    expect(find.text('¿Te avisamos antes de tu cita?'), findsOneWidget);
    await accept(tester);
    expect(find.text('¡Listo! Te avisaremos'), findsOneWidget);
    expect(find.text('Sí, avísame'), findsNothing);
  });

  testWidgets('en Android explica cómo volverlos flotantes', (tester) async {
    await pump(tester, _FakePush(android: true));
    await accept(tester);
    expect(find.textContaining('flotantes'), findsWidgets);
  });

  testWidgets('si lo bloquean, dice cómo desbloquearlo', (tester) async {
    await pump(tester, _FakePush(answer: 'denied'));
    await accept(tester);
    expect(find.text('Los avisos están bloqueados'), findsOneWidget);
  });

  testWidgets('en iPhone sin la app explica cómo instalarla', (tester) async {
    await pump(tester, _FakePush(ios: true));
    expect(find.text('Para recibir avisos en iPhone'), findsOneWidget);
    expect(find.text('Sí, avísame'), findsNothing);
  });
}
