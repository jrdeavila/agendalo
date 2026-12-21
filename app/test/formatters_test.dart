import 'package:agendalo/core/format/formatters.dart';
import 'package:agendalo/core/format/slug.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _type(TextInputFormatter f, String s) =>
    f.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: s));

void main() {
  group('COP', () {
    test('formatea miles con punto', () {
      expect(formatCop(0), r'$ 0');
      expect(formatCop(5000), r'$ 5.000');
      expect(formatCop(25000), r'$ 25.000');
      expect(formatCop(1250000), r'$ 1.250.000');
    });
    test('parse', () {
      expect(parseCop(r'$ 1.250.000'), 1250000);
      expect(parseCop(''), isNull);
    });
    test('formatter mientras se escribe', () {
      expect(_type(const CopInputFormatter(), '25000').text, r'$ 25.000');
      expect(_type(const CopInputFormatter(), '00700').text, r'$ 700');
      expect(_type(const CopInputFormatter(), 'abc').text, '');
    });
  });

  group('Teléfono', () {
    test('formatter', () {
      expect(_type(const ColombianPhoneFormatter(), '3001234567').text, '300 123 4567');
      expect(_type(const ColombianPhoneFormatter(), '30012').text, '300 12');
      expect(_type(const ColombianPhoneFormatter(), '+57 300 123 4567').text, '300 123 4567');
    });
    test('normaliza a E.164', () {
      expect(normalizeColombianMobile('300 123 4567'), '+573001234567');
      expect(normalizeColombianMobile('573001234567'), '+573001234567');
      expect(normalizeColombianMobile('6055701234'), isNull); // fijo, no celular
      expect(normalizeColombianMobile('30012345'), isNull);
    });
    test('link de WhatsApp', () {
      final uri = whatsappLink('+573001234567', 'Hola Ana, ¿agendamos?');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/573001234567');
      expect(uri.queryParameters['text'], 'Hola Ana, ¿agendamos?');
    });
  });

  test('slug compatible con las reglas', () {
    expect(slugify('Barbería El Moño ✂️'), 'barberia-el-mono');
    expect(slugify('  Spa  Luna & Sol!! '), 'spa-luna-sol');
    final long = slugify('a' * 60);
    expect(RegExp(r'^[a-z0-9-]{3,40}$').hasMatch(long), isTrue);
  });
}
