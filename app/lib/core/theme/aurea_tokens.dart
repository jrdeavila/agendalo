import 'package:flutter/material.dart';

/// Tokens de diseño portados de ~/joyeria-mockup/src/styles.css (:root y [data-theme=dark]).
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
    bg: Color(0xFFFAF6EE),
    bg2: Color(0xFFF4ECDD),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF8F2E6),
    ink: Color(0xFF221B12),
    ink2: Color(0xFF4A3F31),
    muted: Color(0xFF7A6D5A),
    line: Color(0x338C682C), // rgb(140 104 44 / .2)
    lineStrong: Color(0x618C682C), // .38
    gold: Color(0xFF8F6A21),
    gold1: Color(0xFFC9A050),
    gold2: Color(0xFFF0D9A0),
    gold3: Color(0xFFA9791F),
    rose: Color(0xFFB9776A),
    ok: Color(0xFF1F7A55),
    info: Color(0xFF2B5F93),
    warn: Color(0xFFA8691A),
    bad: Color(0xFFA3303F),
    okBg: Color(0x1F1F7A55),
    infoBg: Color(0x1F2B5F93),
    warnBg: Color(0x24A8691A),
    badBg: Color(0x1FA3303F),
    shadow1: [
      BoxShadow(color: Color(0x0F5A3E12), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x125A3E12), offset: Offset(0, 6), blurRadius: 18),
    ],
    shadow2: [
      BoxShadow(color: Color(0x145A3E12), offset: Offset(0, 2), blurRadius: 4),
      BoxShadow(color: Color(0x245A3E12), offset: Offset(0, 18), blurRadius: 44),
    ],
    glass: Color(0xC7FFFCF5),
    photoTint: Color(0x1AC9A050),
    isDark: false,
  );

  static const dark = AureaColors(
    bg: Color(0xFF0F0D0A),
    bg2: Color(0xFF15120E),
    surface: Color(0xFF1A1611),
    surface2: Color(0xFF231E17),
    ink: Color(0xFFF5EEDF),
    ink2: Color(0xFFD8CCB6),
    muted: Color(0xFFA69A84),
    line: Color(0x2ED6B062),
    lineStrong: Color(0x5CD6B062),
    gold: Color(0xFFDCB872),
    gold1: Color(0xFFD6AD5C),
    gold2: Color(0xFFF6E2AE),
    gold3: Color(0xFFB98A2C),
    rose: Color(0xFFD9988A),
    ok: Color(0xFF4FC08F),
    info: Color(0xFF7FB0E6),
    warn: Color(0xFFE0A24D),
    bad: Color(0xFFEC7B8A),
    okBg: Color(0x244FC08F),
    infoBg: Color(0x247FB0E6),
    warnBg: Color(0x29E0A24D),
    badBg: Color(0x24EC7B8A),
    shadow1: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x59000000), offset: Offset(0, 8), blurRadius: 22),
    ],
    shadow2: [
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 6),
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 24), blurRadius: 56),
    ],
    glass: Color(0xCC1A1611),
    photoTint: Color(0x1FD6AD5C),
    isDark: true,
  );

  /// Paleta de series de gráficos (PAL en charts.js).
  List<Color> get pal => [gold1, rose, info, ok, warn, bad];

  /// Gradiente de .btn-gold (5 paradas).
  List<Color> get goldStops => [gold3, gold1, gold2, gold1, gold3];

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
        Tone.gold => gold1.withValues(alpha: .16),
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

  /// Cormorant Garamond: títulos y cifras destacadas. Usar `.display.copyWith(fontSize: …)`.
  final TextStyle display;
  final TextStyle eyebrow;
  final TextStyle label;
  final TextStyle body;

  /// Cifras tabulares (.num)
  static const tabular = [FontFeature.tabularFigures()];

  TextStyle d(double size, {FontWeight weight = FontWeight.w600, Color? color, double? height}) =>
      display.copyWith(fontSize: size, fontWeight: weight, color: color, height: height ?? 1.08);

  @override
  AureaText copyWith() => this;

  @override
  AureaText lerp(AureaText? other, double t) => t < .5 ? this : (other ?? this);
}
