import 'package:flutter/painting.dart';

/// Identidad de marca. Nombre provisional: cambiar aquí (y en web/manifest.json + web/index.html).
abstract final class Brand {
  static const name = 'Agéndalo';
  static const tagline = 'Tu agenda, sin libreta.';

  /// Oro legible (texto/acento) — igual a AureaColors.gold del tema claro.
  static const seed = Color(0xFF8F6A21);

  /// Oro champán para gradientes y celebraciones.
  static const accent = Color(0xFFC9A050);
}
