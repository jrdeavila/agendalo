import 'package:flutter/material.dart';

import 'aurea_tokens.dart';
import 'fonts.dart';
import 'motion.dart';

/// Tema construido desde los tokens del mockup. Claro por defecto, oscuro como variante.
ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AureaColors.dark : AureaColors.light;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.gold1,
    onPrimary: c.isDark ? const Color(0xFF0B1F3A) : Colors.white,
    primaryContainer: c.gold2,
    onPrimaryContainer: const Color(0xFF0B1F3A),
    secondary: c.rose,
    onSecondary: Colors.white,
    tertiary: c.info,
    onTertiary: Colors.white,
    error: c.bad,
    onError: Colors.white,
    surface: c.bg,
    onSurface: c.ink,
    onSurfaceVariant: c.muted,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface2,
    surfaceContainerHigh: c.surface2,
    surfaceContainerHighest: c.bg2,
    outline: c.lineStrong,
    outlineVariant: c.line,
    inverseSurface: c.ink,
    onInverseSurface: c.bg,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
  final textTheme = AureaFonts.sansTheme(base.textTheme).apply(bodyColor: c.ink, displayColor: c.ink);

  final display = AureaFonts.display(TextStyle(
    color: c.ink,
    letterSpacing: -0.2,
    fontFeatures: const [FontFeature.liningFigures()],
  ));
  final aText = AureaText(
    display: display,
    eyebrow: AureaFonts.sans(TextStyle(
      fontSize: 10.9,
      letterSpacing: 2.2,
      color: c.gold,
      fontWeight: FontWeight.w600,
    )),
    label: AureaFonts.sans(TextStyle(
      fontSize: 11.5,
      letterSpacing: .46,
      color: c.muted,
      fontWeight: FontWeight.w600,
    )),
    body: AureaFonts.sans(TextStyle(fontSize: 15, color: c.ink, height: 1.45)),
  );

  return base.copyWith(
    extensions: [c, aText],
    textTheme: textTheme.copyWith(
      headlineLarge: display.copyWith(fontSize: 33, fontWeight: FontWeight.w500),
      headlineMedium: display.copyWith(fontSize: 26, fontWeight: FontWeight.w600),
      headlineSmall: display.copyWith(fontSize: 21, fontWeight: FontWeight.w600),
      titleLarge: display.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 14.5),
    ),
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: c.bg,
    dividerColor: c.line,
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    splashFactory: InkSparkle.splashFactory,
    hoverColor: c.surface2,
    focusColor: c.gold1.withValues(alpha: .22),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.gold1,
      selectionColor: c.gold2,
      selectionHandleColor: c.gold1,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.ink,
      titleTextStyle: display.copyWith(fontSize: 23, fontWeight: FontWeight.w600),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(8)),
      textStyle: TextStyle(color: c.bg, fontSize: 12),
      waitDuration: const Duration(milliseconds: 400),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.gold1 : null),
      checkColor: WidgetStatePropertyAll(c.isDark ? const Color(0xFF0B1F3A) : Colors.white),
      side: BorderSide(color: c.lineStrong, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.surface : c.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.gold1 : c.surface2),
      trackOutlineColor: WidgetStatePropertyAll(c.lineStrong),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.gold1, linearTrackColor: c.surface2),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: c.ink),
    // Material widgets que aún usen estos temas heredan la forma del mockup.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AureaColors.sol,
        foregroundColor: const Color(0xFF0B1F3A),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ARadius.btn)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        animationDuration: Motion.fast,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.gold, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
    ),
  );
}
