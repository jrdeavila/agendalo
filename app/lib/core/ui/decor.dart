import 'package:flutter/material.dart';

import '../media/cloudinary.dart';
import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';
import 'aurea_icons.dart';

/// Gradiente de `.gold-text`; lo comparten los textos y superficies con brillo.
LinearGradient goldSheen(AureaColors c, {GradientTransform? transform}) => LinearGradient(
      colors: [c.gold3, c.gold1, c.gold2, c.gold1, c.gold3],
      stops: const [0, .4, .55, .78, 1],
      tileMode: TileMode.repeated,
      transform: transform,
    );

/// `.gold-text` (+ `.gold-shimmer`: el brillo recorre el texto cada 6 s).
class GoldText extends StatefulWidget {
  const GoldText(this.text, {super.key, this.style, this.shimmer = false});
  final String text;
  final TextStyle? style;
  final bool shimmer;

  @override
  State<GoldText> createState() => _GoldTextState();
}

class _GoldTextState extends State<GoldText> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    if (widget.shimmer) _c.repeat();
  }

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
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) {
          // background-size 220 %, background-position que avanza 0 → 220 %
          final w = rect.width * 2.2;
          final dx = -_c.value * w;
          return goldSheen(c).createShader(Rect.fromLTWH(rect.left + dx, rect.top, w, rect.height));
        },
        child: child,
      ),
      child: Text(widget.text, style: widget.style),
    );
  }
}

/// `.sparkle` — dos destellos tipo gema desfasados 1.8 s (ciclo de 3.6 s).
class Sparkle extends StatefulWidget {
  const Sparkle({super.key, required this.child});
  final Widget child;

  @override
  State<Sparkle> createState() => _SparkleState();
}

class _SparkleState extends State<Sparkle> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // keyframes twinkle: 0,70,100 % → o0 s.4 | 80 % → o1 s1.3 | 90 % → o0 s.6
  static (double, double) _twinkle(double t) {
    if (t < .7) return (0, .4);
    if (t < .8) {
      final k = (t - .7) / .1;
      return (k, .4 + .9 * k);
    }
    if (t < .9) {
      final k = (t - .8) / .1;
      return (1 - k, 1.3 - .7 * k);
    }
    final k = (t - .9) / .1;
    return (0, .6 - .2 * k);
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    Widget star(double phase) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final (o, s) = _twinkle((_c.value + phase) % 1);
            return Opacity(
              opacity: o,
              child: Transform.scale(
                scale: s,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, .18, .6]),
                  ),
                ),
              ),
            );
          },
        );
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight.isFinite ? box.maxHeight : 200.0;
      final w = box.maxWidth.isFinite ? box.maxWidth : 200.0;
      return Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
        widget.child,
        Positioned(top: h * .14, right: w * .12, child: IgnorePointer(child: star(0))),
        Positioned(bottom: h * .20, left: w * .16, child: IgnorePointer(child: star(.5))),
      ]);
    });
  }
}

/// `.photo` — foto de Cloudinary (id, URL o ruta vieja `assets/img/...`) con tinte dorado cálido (soft-light), saturación .92 y zoom 1.06 al pasar el cursor.
class TintedPhoto extends StatefulWidget {
  const TintedPhoto(this.src, {super.key, this.radius = 0, this.zoomOnHover = true, this.semanticLabel, this.hovering});
  final String src;
  final double radius;
  final bool zoomOnHover;
  final String? semanticLabel;

  /// Si se pasa, el zoom lo controla el padre (p. ej. hover en toda la tarjeta).
  final bool? hovering;

  @override
  State<TintedPhoto> createState() => _TintedPhotoState();
}

class _TintedPhotoState extends State<TintedPhoto> {
  bool _hover = false;

  static const _saturate92contrast103 = <double>[
    0.9524, 0.0548, 0.0072, 0, -3.8, //
    0.0163, 0.9909, 0.0072, 0, -3.8,
    0.0163, 0.0548, 0.9433, 0, -3.8,
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final zoom = widget.zoomOnHover && (widget.hovering ?? _hover);
    final fallback = ColoredBox(
      color: c.surface2,
      child: Center(child: AIcon(AI.gem, size: 28, color: c.gold)),
    );
    Widget img = widget.src.isEmpty
        ? fallback
        : LayoutBuilder(builder: (context, box) {
            final dpr = MediaQuery.devicePixelRatioOf(context);
            return Image.network(
              cloudinaryUrl(widget.src, width: box.maxWidth * dpr, height: box.maxHeight * dpr),
              fit: BoxFit.cover,
              width: box.maxWidth.isFinite ? box.maxWidth : null,
              height: box.maxHeight.isFinite ? box.maxHeight : null,
              semanticLabel: widget.semanticLabel,
              excludeFromSemantics: widget.semanticLabel == null,
              frameBuilder: (context, child, frame, sync) => sync
                  ? child
                  : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: Motion.medium, curve: Motion.gem, child: child),
              errorBuilder: (context, _, _) => fallback,
            );
          });
    img = ColorFiltered(colorFilter: const ColorFilter.matrix(_saturate92contrast103), child: img);
    img = ColorFiltered(colorFilter: ColorFilter.mode(c.photoTint, BlendMode.softLight), child: img);
    img = AnimatedScale(scale: zoom ? 1.06 : 1, duration: const Duration(milliseconds: 800), curve: Motion.gem, child: img);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: ColoredBox(color: c.surface2, child: SizedBox.expand(child: img)),
      ),
    );
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

/// Avatar con iniciales en serif dorada (`rounded-full bg-surface2 border border-line display text-gold`).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 40, this.ring = false});
  final String name;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surface2,
        shape: BoxShape.circle,
        border: Border.all(color: ring ? c.gold1 : c.line, width: ring ? 2 : 1),
      ),
      child: Text(
        initialsOf(name),
        style: context.at.d(size * .45, color: c.gold, height: 1),
      ),
    );
  }
}

/// Foto de la persona (Cloudinary) o, si no tiene, sus iniciales.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.photo, this.size = 40, this.ring = false});
  final String name;
  final String? photo;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final p = photo;
    if (p == null || p.isEmpty) return InitialsAvatar(name, size: size, ring: ring);
    final c = context.au;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring ? 2 : 1),
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring ? c.gold1 : c.line),
      child: ClipOval(
        child: Image.network(
          cloudinaryUrl(p, width: size * MediaQuery.devicePixelRatioOf(context), height: size * MediaQuery.devicePixelRatioOf(context)),
          fit: BoxFit.cover,
          semanticLabel: name,
          errorBuilder: (context, _, _) => InitialsAvatar(name, size: size, ring: ring),
        ),
      ),
    );
  }
}

/// Cuadro dorado con ícono (logo del sidebar / login).
class GoldBadge extends StatelessWidget {
  const GoldBadge({super.key, this.size = 40, this.icon = AI.scissors, this.radius});
  final double size;
  final AI icon;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius ?? size * .3),
        gradient: LinearGradient(
          begin: const Alignment(-1, -.47),
          end: const Alignment(3.4, .47),
          colors: c.goldStops,
          stops: const [0, .35, .52, .68, 1],
        ),
        boxShadow: const [BoxShadow(color: Color(0x59B98A2C), blurRadius: 18, offset: Offset(0, 6))],
      ),
      alignment: Alignment.center,
      child: AIcon(icon, size: size * .5, color: const Color(0xFF2A1D05)),
    );
  }
}
