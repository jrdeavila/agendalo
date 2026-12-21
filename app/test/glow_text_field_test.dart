import 'package:agendalo/core/format/formatters.dart';
import 'package:agendalo/core/theme/app_theme.dart';
import 'package:agendalo/core/theme/fonts.dart';
import 'package:agendalo/core/ui/aurea_icons.dart';
import 'package:agendalo/core/widgets/fields/glow_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => AureaFonts.useGoogleFonts = false);

  Finder alertIcon() => find.byWidgetPredicate((w) => w is AIcon && w.icon == AI.alert);

  testWidgets('muestra error animado y luego check al corregir', (tester) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Form(
          key: form,
          child: const GlowTextField(label: 'Correo', validator: Validators.email),
        ),
      ),
    ));

    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    // Error propio (animado, con ícono); el nativo de Flutter queda oculto con tamaño 0.
    expect(alertIcon(), findsOneWidget);
    expect(find.text('Escribe tu correo'), findsWidgets);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

    await tester.enterText(find.byType(TextFormField), 'ana@correo.com');
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu correo'), findsNothing);
    expect(alertIcon(), findsNothing);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
