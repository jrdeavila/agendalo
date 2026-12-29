import 'package:flutter/painting.dart';

/// Identidad de marca. Nombre provisional: cambiar aquí (y en web/manifest.json + web/index.html).
abstract final class Brand {
  static const name = 'Agéndalo';
  static const tagline = 'Tu agenda, sin libreta.';
  static const by = 'R&F Solutions';

  /// Verde Profundo: texto/acento sobre fondo claro (AureaColors.gold).
  static const seed = Color(0xFF08754F);

  /// Verde Solución: acentos y celebraciones.
  static const accent = Color(0xFF12C48B);
}
