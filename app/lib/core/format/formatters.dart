import 'package:flutter/services.dart';

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// 1250000 → "1.250.000"
String formatThousands(int value) {
  final neg = value < 0;
  final s = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${neg ? '-' : ''}$buf';
}

/// 25000 → "$ 25.000"  (pesos colombianos, sin decimales)
String formatCop(int value) => value < 0 ? '-\$ ${formatThousands(-value)}' : '\$ ${formatThousands(value)}';

/// Cifras cortas para ejes: 1250000 → "1,3 M", 25000 → "25 k" (charts.short).
String shortNumber(num n) {
  if (n >= 1e6) return '${(n / 1e6).toStringAsFixed(n >= 1e7 ? 0 : 1).replaceAll('.', ',')} M';
  if (n >= 1e3) return '${(n / 1e3).round()} k';
  return ((n * 10).round() / 10).toString().replaceAll('.', ',').replaceAll(RegExp(r',0$'), '');
}

/// "$ 25.000" → 25000 ; vacío → null
int? parseCop(String text) {
  final d = _digits(text);
  return d.isEmpty ? null : int.parse(d);
}

/// Formatea mientras se escribe: "25000" → "$ 25.000".
class CopInputFormatter extends TextInputFormatter {
  const CopInputFormatter({this.maxDigits = 9});
  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _digits(newValue.text);
    if (d.length > maxDigits) d = d.substring(0, maxDigits);
    d = d.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (d.isEmpty) return const TextEditingValue();
    final text = formatCop(int.parse(d));
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Celular colombiano mientras se escribe: "3001234567" → "300 123 4567".
class ColombianPhoneFormatter extends TextInputFormatter {
  const ColombianPhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _digits(newValue.text);
    if (d.startsWith('57') && d.length > 10) d = d.substring(2); // pegado con indicativo
    if (d.length > 10) d = d.substring(0, 10);
    final text = formatPhoneDigits(d);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

String formatPhoneDigits(String d) {
  if (d.length <= 3) return d;
  if (d.length <= 6) return '${d.substring(0, 3)} ${d.substring(3)}';
  return '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}';
}

/// Normaliza a E.164 (+57XXXXXXXXXX). Devuelve null si no es un celular colombiano válido.
String? normalizeColombianMobile(String input) {
  var d = _digits(input);
  if (d.startsWith('57') && d.length == 12) d = d.substring(2);
  if (d.length != 10 || !d.startsWith('3')) return null;
  return '+57$d';
}

/// Link wa.me con mensaje armado (canal de recordatorio gratuito).
Uri whatsappLink(String e164Phone, String message) =>
    Uri.https('wa.me', '/${e164Phone.replaceAll('+', '')}', {'text': message});

abstract final class Validators {
  static String? required(String v, [String msg = 'Este campo es obligatorio']) =>
      v.trim().isEmpty ? msg : null;

  static String? email(String v) {
    if (v.trim().isEmpty) return 'Escribe tu correo';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v.trim()) ? null : 'Ese correo no se ve bien';
  }

  static String? password(String v) =>
      v.length < 8 ? 'Mínimo 8 caracteres' : null;

  static String? phone(String v) =>
      normalizeColombianMobile(v) == null ? 'Debe ser un celular de 10 dígitos (3XX)' : null;

  static String? price(String v) {
    final n = parseCop(v);
    if (n == null) return 'Escribe el precio';
    return n < 1000 ? 'El precio parece muy bajo' : null;
  }
}
