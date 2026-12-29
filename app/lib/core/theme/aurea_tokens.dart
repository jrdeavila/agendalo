import 'package:flutter/material.dart';

/// Colores del manual de identidad de R&F Solutions (claro y oscuro).
/// `gold*` es el acento (el nombre viene del mockup): azul noche y azul Guatapurí en claro,
/// verde en oscuro. En claro el verde queda para estados y logo. El amarillo [sol] es para
/// llamados a la acción, siempre con texto [onSol]; nunca como texto sobre fondo claro.
@immutable
class AureaColors extends ThemeExtension<AureaColors> {
  const AureaColors({
    required this.bg,
    required this.bg2,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.gold,
    required this.gold1,
    required this.gold2,
    required this.gold3,
    required this.rose,
    required this.ok,
    required this.info,
    required this.warn,
    required this.bad,
    required this.okBg,
    required this.infoBg,
    required this.warnBg,
    required this.badBg,
    required this.shadow1,
    required this.shadow2,
    required this.glass,
    required this.photoTint,
    required this.isDark,
  });

  final Color bg, bg2, surface, surface2, ink, ink2, muted, line, lineStrong;
  final Color gold, gold1, gold2, gold3, rose;
  final Color ok, info, warn, bad, okBg, infoBg, warnBg, badBg;
  final List<BoxShadow> shadow1, shadow2;
  final Color glass, photoTint;
  final bool isDark;

  static const light = AureaColors(
    bg: Color(0xFFF5F6F8),
    bg2: Color(0xFFF1F3F6),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF4F6F8),
    ink: Color(0xFF0B1F3A),
    ink2: Color(0xFF2A3D59),
    muted: Color(0xFF4A5A70),
    line: Color(0x1F0B1F3A),
    lineStrong: Color(0x3D0B1F3A),
    gold: Color(0xFF0B1F3A),
    gold1: Color(0xFF1668B3),
    gold2: Color(0xFFC7DDF2),
    gold3: Color(0xFF0B1F3A),
    rose: Color(0xFFD9534F),
    ok: Color(0xFF08754F),
    info: Color(0xFF1668B3),
    warn: Color(0xFF8A5A00),
    bad: Color(0xFFA3303F),
    okBg: Color(0x1F08754F),
    infoBg: Color(0x1F1668B3),
    warnBg: Color(0x33FFC21C),
    badBg: Color(0x1FA3303F),
    shadow1: [
      BoxShadow(color: Color(0x0F0B1F3A), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x120B1F3A), offset: Offset(0, 6), blurRadius: 18),
    ],
    shadow2: [
      BoxShadow(color: Color(0x140B1F3A), offset: Offset(0, 2), blurRadius: 4),
      BoxShadow(color: Color(0x240B1F3A), offset: Offset(0, 18), blurRadius: 44),
    ],
    glass: Color(0xC7F5F6F8),
    photoTint: Color(0x1A0B1F3A),
    isDark: false,
  );

  static const dark = AureaColors(
    bg: Color(0xFF07152A),
    bg2: Color(0xFF0A1A32),
    surface: Color(0xFF0B1F3A),
    surface2: Color(0xFF13294A),
    ink: Color(0xFFF7F5EF),
    ink2: Color(0xFFCBD5E3),
    muted: Color(0xFF93A3BA),
    line: Color(0x24FFFFFF),
    lineStrong: Color(0x47FFFFFF),
    gold: Color(0xFF12C48B),
    gold1: Color(0xFF12C48B),
    gold2: Color(0xFFA7ECD2),
    gold3: Color(0xFF0C9A6D),
    rose: Color(0xFFF08A9B),
    ok: Color(0xFF12C48B),
    info: Color(0xFF6FB2EC),
    warn: Color(0xFFFFC21C),
    bad: Color(0xFFEC7B8A),
    okBg: Color(0x2412C48B),
    infoBg: Color(0x246FB2EC),
    warnBg: Color(0x29FFC21C),
    badBg: Color(0x24EC7B8A),
    shadow1: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x59000000), offset: Offset(0, 8), blurRadius: 22),
    ],
    shadow2: [
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 6),
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 24), blurRadius: 56),
    ],
    glass: Color(0xCC0B1F3A),
    photoTint: Color(0x1F12C48B),
    isDark: true,
  );

  /// Paleta de series de gráficos (PAL en charts.js).
  List<Color> get pal => [gold1, isDark ? info : const Color(0xFF0B1F3A), sol, rose, ok, bad];

  static const sol = Color(0xFFFFC21C); // Amarillo Cañaguate
  static const onSol = Color(0xFF0B1F3A); // Azul Noche

  /// Gradiente del botón principal (5 paradas).
  List<Color> get goldStops => const [sol, sol, Color(0xFFFFD45C), sol, sol];

  Color toneColor(Tone t) => switch (t) {
        Tone.ok => ok,
        Tone.info => info,
        Tone.warn => warn,
        Tone.bad => bad,
        Tone.gold => gold,
        Tone.muted => muted,
      };

  Color toneBg(Tone t) => switch (t) {
        Tone.ok => okBg,
        Tone.info => infoBg,
        Tone.warn => warnBg,
        Tone.bad => badBg,
        Tone.gold => isDark ? gold1.withValues(alpha: .16) : surface2,
        Tone.muted => surface2,
      };

  @override
  AureaColors copyWith() => this;

  @override
  AureaColors lerp(AureaColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AureaColors(
      bg: c(bg, other.bg),
      bg2: c(bg2, other.bg2),
      surface: c(surface, other.surface),
      surface2: c(surface2, other.surface2),
      ink: c(ink, other.ink),
      ink2: c(ink2, other.ink2),
      muted: c(muted, other.muted),
      line: c(line, other.line),
      lineStrong: c(lineStrong, other.lineStrong),
      gold: c(gold, other.gold),
      gold1: c(gold1, other.gold1),
      gold2: c(gold2, other.gold2),
      gold3: c(gold3, other.gold3),
      rose: c(rose, other.rose),
      ok: c(ok, other.ok),
      info: c(info, other.info),
      warn: c(warn, other.warn),
      bad: c(bad, other.bad),
      okBg: c(okBg, other.okBg),
      infoBg: c(infoBg, other.infoBg),
      warnBg: c(warnBg, other.warnBg),
      badBg: c(badBg, other.badBg),
      shadow1: t < .5 ? shadow1 : other.shadow1,
      shadow2: t < .5 ? shadow2 : other.shadow2,
      glass: c(glass, other.glass),
      photoTint: c(photoTint, other.photoTint),
      isDark: t < .5 ? isDark : other.isDark,
    );
  }
}

enum Tone { ok, info, warn, bad, gold, muted }

/// Radios del mockup (rem × 16).
abstract final class ARadius {
  static const card = 17.6; // --radius-card 1.1rem
  static const btn = 12.8; // .btn 0.8rem
  static const btnSm = 10.4;
  static const input = 12.0;
  static const tile = 12.0; // rounded-xl
  static const pill = 99.0;
}

extension AureaContext on BuildContext {
  AureaColors get au => Theme.of(this).extension<AureaColors>()!;
  AureaText get at => Theme.of(this).extension<AureaText>()!;
  bool get reduceMotion => MediaQuery.maybeOf(this)?.disableAnimations ?? false;
}

/// Estilos de texto auxiliares (.display, .eyebrow, .label, .num).
@immutable
class AureaText extends ThemeExtension<AureaText> {
  const AureaText({required this.display, required this.eyebrow, required this.label, required this.body});

  /// Sora: títulos y cifras destacadas. Usar `.display.copyWith(fontSize: …)`.
  final TextStyle display;
  final TextStyle eyebrow;
  final TextStyle label;
  final TextStyle body;

  /// Cifras tabulares (.num)
  static const tabular = [FontFeature.tabularFigures()];

  TextStyle d(double size, {FontWeight weight = FontWeight.w600, Color? color, double? height}) =>
      // Sora es más ancha que la serif del mockup: se reduce para que los tamaños sigan cabiendo.
      display.copyWith(fontSize: size * .82, fontWeight: weight, color: color, height: height ?? 1.08);

  @override
  AureaText copyWith() => this;

  @override
  AureaText lerp(AureaText? other, double t) => t < .5 ? this : (other ?? this);
}
