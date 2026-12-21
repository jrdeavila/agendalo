import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Cormorant Garamond (display) + Inter (interfaz), como el mockup.
/// En tests se desactiva google_fonts (no hay red) y se usa la fuente por defecto.
abstract final class AureaFonts {
  static bool useGoogleFonts = true;

  static TextStyle display([TextStyle? s]) =>
      useGoogleFonts ? GoogleFonts.cormorantGaramond(textStyle: s) : (s ?? const TextStyle());

  static TextStyle sans([TextStyle? s]) => useGoogleFonts ? GoogleFonts.inter(textStyle: s) : (s ?? const TextStyle());

  static TextTheme sansTheme(TextTheme base) => useGoogleFonts ? GoogleFonts.interTextTheme(base) : base;
}
