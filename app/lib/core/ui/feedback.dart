import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format/formatters.dart';
import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';

export 'motion_fx.dart' show Pop;

/// `.chip` con punto: estados con color Y texto.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.tone = Tone.muted, this.dot = true, this.leading});
  final String text;
  final Tone tone;
  final bool dot;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final fg = c.toneColor(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9.6, vertical: 2.4),
      decoration: BoxDecoration(color: c.toneBg(tone), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 5.6, children: [
        if (leading != null) leading! else if (dot) Container(width: 6.7, height: 6.7, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        Text(text,
            maxLines: 1,
            style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w600, fontFeatures: AureaText.tabular)),
      ]),
    );
  }
}

/// `.kbd`
class Kbd extends StatelessWidget {
  const Kbd(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.4, vertical: 1.6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(5.6),
        border: Border(
          top: BorderSide(color: c.lineStrong),
          left: BorderSide(color: c.lineStrong),
          right: BorderSide(color: c.lineStrong),
          bottom: BorderSide(color: c.lineStrong, width: 2),
        ),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.2, color: c.muted, fontWeight: FontWeight.w600)),
    );
  }
}

/// `.live-dot` — punto con pulso (en línea / sin conexión).
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.off = false, this.color});
  final bool off;
  final Color? color;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? (widget.off ? context.au.bad : context.au.ok);
    if (context.reduceMotion) _c.stop();
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = (_c.value / .7).clamp(0.0, 1.0); // 0→70 %: 0 → 8 px, luego transparente
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: (1 - t) * .9), spreadRadius: 8 * t),
            ],
          ),
        );
      },
    );
  }
}

/// `.spinner`
class GoldSpinner extends StatefulWidget {
  const GoldSpinner({super.key, this.size = 16});
  final double size;

  @override
  State<GoldSpinner> createState() => _GoldSpinnerState();
}

class _GoldSpinnerState extends State<GoldSpinner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return RotationTransition(
      turns: _c,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _SpinnerPainter(track: c.lineStrong, arc: c.gold1),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter({required this.track, required this.arc});
  final Color track;
  final Color arc;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawOval(r, p..color = track);
    canvas.drawArc(r, -math.pi * .75, math.pi / 2, false, p..color = arc);
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.arc != arc || old.track != track;
}

/// `.skeleton` con barrido dorado (1.4 s).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 9.6});
  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Semantics(
      label: 'Cargando',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: SizedBox(
          height: widget.height,
          width: widget.width,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface2,
                gradient: LinearGradient(
                  begin: Alignment(-3 + _c.value * 4, 0),
                  end: Alignment(-1 + _c.value * 4, 0),
                  colors: [c.surface2, c.gold1.withValues(alpha: .22), c.surface2],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum CountFormat { cop, integer, pct, minutes }

/// `x-count` — número que sube desde el valor anterior (900 ms, ease-out cúbico).
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.format = CountFormat.integer, this.style});
  final num value;
  final CountFormat format;
  final TextStyle? style;

  static String formatValue(num v, CountFormat f) => switch (f) {
        CountFormat.cop => formatCop(v.round()),
        CountFormat.integer => formatThousands(v.round()),
        CountFormat.pct => '${_pct(v)} %',
        CountFormat.minutes => '${v.round()} min',
      };

  static String _pct(num v) {
    final s = v.toStringAsFixed(1).replaceAll('.', ',');
    return s.endsWith(',0') ? s.substring(0, s.length - 2) : s;
  }

  @override
  Widget build(BuildContext context) {
    final st = (style ?? const TextStyle()).copyWith(fontFeatures: AureaText.tabular);
    if (context.reduceMotion) return Text(formatValue(value, format), style: st, maxLines: 1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(formatValue(v, format), style: st, maxLines: 1, softWrap: false),
    );
  }
}

/// Divisor `border-line`
class LineDivider extends StatelessWidget {
  const LineDivider({super.key, this.vertical = 0});
  final double vertical;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.symmetric(vertical: vertical), child: Divider(color: context.au.line, height: 1));
}

/// Pequeño ayudante de duración usado por los toasts y overlays.
const kToastDuration = Duration(milliseconds: 3600);
const kMotionMedium = Motion.medium;
