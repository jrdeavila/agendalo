import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';

/// `.card` (+ `.card-hover`): superficie con borde fino dorado y sombra cálida.
class AureaCard extends StatefulWidget {
  const AureaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.hover = false,
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = ARadius.card,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool hover;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final bool clip;

  @override
  State<AureaCard> createState() => _AureaCardState();
}

class _AureaCardState extends State<AureaCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final lift = (widget.hover || widget.onTap != null) && _hover;
    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.clip) {
      content = ClipRRect(borderRadius: BorderRadius.circular(widget.radius - 1), child: content);
    }
    final card = AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.gem,
      transform: Matrix4.translationValues(0, lift ? -3 : 0, 0),
      decoration: BoxDecoration(
        color: widget.color ?? c.surface,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: widget.borderColor ?? (lift ? c.lineStrong : c.line)),
        boxShadow: lift ? c.shadow2 : c.shadow1,
      ),
      child: widget.onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(widget.radius),
                onTap: widget.onTap,
                child: content,
              ),
            ),
    );
    if (!widget.hover && widget.onTap == null) return card;
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: card,
    );
  }
}

/// `.edge-gold`: borde dorado cónico que gira lentamente (9 s).
class GoldEdgeCard extends StatefulWidget {
  const GoldEdgeCard({super.key, required this.child, this.radius = ARadius.card});
  final Widget child;
  final double radius;

  @override
  State<GoldEdgeCard> createState() => _GoldEdgeCardState();
}

class _GoldEdgeCardState extends State<GoldEdgeCard> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    if (context.reduceMotion) _c.stop();
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: c.shadow1,
          gradient: SweepGradient(
            colors: [c.gold3, c.gold2, c.gold3, c.line, c.gold3],
            transform: GradientRotation(_c.value * 2 * math.pi),
          ),
        ),
        padding: const EdgeInsets.all(1),
        child: child,
      ),
      child: Container(
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(widget.radius - 1)),
        clipBehavior: Clip.antiAlias,
        child: widget.child,
      ),
    );
  }
}

/// `.glass`: panel translúcido con desenfoque (solo para elementos flotantes).
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = ARadius.card,
    this.padding = EdgeInsets.zero,
    this.border = true,
    this.borderRadius,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;
  final bool border;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final br = borderRadius ?? BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(borderRadius: br, boxShadow: shadow ? c.shadow2 : null),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: c.glass,
              borderRadius: br,
              border: border ? Border.all(color: c.line) : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Fondo de la app. Claro: patrón de puntos neutro del manual (sin halos de color, que
/// sobre el blanco algodón se ven como un teñido). Oscuro: dos halos suaves.
class AureaBackground extends StatelessWidget {
  const AureaBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Motion.gem,
      color: c.bg,
      child: Stack(fit: StackFit.expand, children: [
        IgnorePointer(
          child: CustomPaint(
            painter: c.isDark ? _HaloPainter(gold: c.gold1, rose: c.rose) : _DotsPainter(c.ink.withValues(alpha: .07)),
          ),
        ),
        child,
      ]),
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.gold, required this.rose});
  final Color gold;
  final Color rose;

  @override
  void paint(Canvas canvas, Size size) {
    // radial-gradient(1100px 520px at 85% -10%, gold/.13) y (900px 480px at -10% 110%, rose/.10)
    void halo(Offset center, Size r, Color color, double alpha) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(1, r.height / r.width);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          stops: const [0, .6],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r.width));
      canvas.drawCircle(Offset.zero, r.width, paint);
      canvas.restore();
    }

    halo(Offset(size.width * .85, -size.height * .1), const Size(1100, 520), gold, .13);
    halo(Offset(-size.width * .1, size.height * 1.1), const Size(900, 480), rose, .10);
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.gold != gold || old.rose != rose;
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = 14.0; y < size.height; y += 28) {
      for (var x = 14.0; x < size.width; x += 28) {
        canvas.drawCircle(Offset(x, y), 1.4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

/// Celda interna `rounded-xl bg-surface2 p-3` (mini-KPI dentro de tarjetas).
class Tile extends StatelessWidget {
  const Tile({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: context.au.surface2, borderRadius: BorderRadius.circular(ARadius.tile)),
        child: child,
      );
}
