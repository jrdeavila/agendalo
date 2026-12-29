import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../format/formatters.dart';
import '../theme/aurea_tokens.dart';
import '../theme/fonts.dart';
import '../theme/motion.dart';

/// Gráficos hechos a mano, port de ~/joyeria-mockup/js/app/charts.js.

TextPainter _tp(String text, TextStyle style, {TextAlign align = TextAlign.left}) =>
    TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textAlign: align)..layout();

void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
  // stroke-dasharray="3 5"
  final total = (b - a).distance;
  final dir = (b - a) / total;
  var d = 0.0;
  while (d < total) {
    canvas.drawLine(a + dir * d, a + dir * math.min(d + 3, total), paint);
    d += 8;
  }
}

/// Anima un valor 0→1 al aparecer (y al cambiar los datos).
class _Animated extends StatefulWidget {
  const _Animated({required this.duration, required this.builder, required this.dataKey});
  final Duration duration;
  final Object dataKey;
  final Widget Function(double t) builder;

  @override
  State<_Animated> createState() => _AnimatedState();
}

class _AnimatedState extends State<_Animated> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);

  void _run() => _c.forward(from: 0);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(_Animated old) {
    super.didUpdateWidget(old);
    if (old.dataKey != widget.dataKey) _run();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.builder(1);
    return AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(_c.value));
  }
}

// ---------------------------------------------------------------- LÍNEA

/// Línea suavizada con área dorada, grilla punteada y punto final.
/// Se dibuja en 1.6 s (draw), el área aparece en 1.4 s tras .4 s, el punto hace pop a los 1.6 s.
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.values, this.labels = const [], this.height = 220, this.semanticLabel});
  final List<num> values;
  final List<String> labels;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    if (values.isEmpty) return SizedBox(height: height);
    return Semantics(
      label: semanticLabel ?? 'Gráfico de línea',
      child: SizedBox(
        height: height,
        child: _Animated(
          duration: const Duration(milliseconds: 2200),
          dataKey: Object.hashAll(values),
          builder: (t) => CustomPaint(
            size: Size.infinite,
            painter: _LinePainter(values: values, labels: labels, t: t, c: c),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.labels, required this.t, required this.c});
  final List<num> values;
  final List<String> labels;
  final double t; // 0..1 sobre 2.2 s
  final AureaColors c;

  double _phase(double startMs, double durMs) =>
      ((t * 2200 - startMs) / durMs).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    const pl = 44.0, pr = 12.0, pt = 12.0, pb = 26.0;
    final w = size.width, h = size.height;
    final iw = w - pl - pr, ih = h - pt - pb;
    final maxV = values.fold<double>(0, (m, v) => math.max(m, v.toDouble())) * 1.1;
    final max = maxV <= 0 ? 1.0 : maxV;
    double x(int i) => pl + (i / math.max(1, values.length - 1)) * iw;
    double y(num v) => pt + ih - (v / max) * ih;

    final grid = Paint()
      ..color = c.line
      ..strokeWidth = 1;
    final axis = TextStyle(fontSize: 10, color: c.muted, fontFamily: AureaFonts.sans().fontFamily);
    for (var k = 0; k <= 4; k++) {
      final v = max / 4 * k;
      final yy = y(v);
      _dashedLine(canvas, Offset(pl, yy), Offset(w - pr, yy), grid);
      final tp = _tp(shortNumber(v), axis);
      tp.paint(canvas, Offset(pl - 8 - tp.width, yy - 6));
    }
    // Solo las etiquetas que caben (~56 px cada una), siempre incluyendo la última.
    final n = math.min(labels.length, values.length);
    final step = n <= 1 ? 1 : math.max(1, (n * 56 / (w - pl - pr)).ceil());
    for (var i = 0; i < n; i++) {
      if (labels[i].isEmpty || ((n - 1 - i) % step != 0)) continue;
      final tp = _tp(labels[i], axis);
      tp.paint(canvas, Offset(x(i) - tp.width / 2, h - 16));
    }

    final pts = [for (var i = 0; i < values.length; i++) Offset(x(i), y(values[i]))];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final cx = (pts[i - 1].dx + pts[i].dx) / 2;
      path.cubicTo(cx, pts[i - 1].dy, cx, pts[i].dy, pts[i].dx, pts[i].dy);
    }

    // Área (fade-in 1.4 s, retraso .4 s)
    final area = Path.from(path)
      ..lineTo(pts.last.dx, pt + ih)
      ..lineTo(pts.first.dx, pt + ih)
      ..close();
    final aT = _phase(400, 1400);
    canvas.drawPath(
      area,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, pt),
          Offset(0, pt + ih),
          [c.gold1.withValues(alpha: (c.isDark ? .35 : .12) * aT), c.gold1.withValues(alpha: 0)],
        ),
    );

    // Trazo (draw 1.6 s, retraso .15 s, ease-gem)
    final dT = Motion.gem.transform(_phase(150, 1600));
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (a, m) => a + m.length);
    var remaining = total * dT;
    final drawn = Path();
    for (final m in metrics) {
      final len = math.min(remaining, m.length);
      if (len <= 0) break;
      drawn.addPath(m.extractPath(0, len), Offset.zero);
      remaining -= len;
    }
    canvas.drawPath(
      drawn,
      Paint()
        ..color = c.gold1
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Punto final (pop .5 s a los 1.6 s)
    final pT = Motion.gem.transform(_phase(1600, 500));
    if (pT > 0) {
      final r = 4.5 * (.94 + .06 * pT);
      canvas.drawCircle(pts.last, r + 2, Paint()..color = c.surface.withValues(alpha: pT));
      canvas.drawCircle(pts.last, r, Paint()..color = c.gold1.withValues(alpha: pT));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.t != t || old.values != values || old.c != c;
}

// ---------------------------------------------------------------- BARRAS

class BarItem {
  const BarItem(this.label, this.value, {this.color});
  final String label;
  final num value;
  final Color? color;
}

/// Barras que crecen desde abajo (0.9 s, escalonadas 28 ms), con tooltip.
class BarChart extends StatefulWidget {
  const BarChart({super.key, required this.items, this.height = 220, this.mono = false, this.unit = '', this.money = false, this.semanticLabel});
  final List<BarItem> items;
  final double height;
  final bool mono;
  final String unit;
  final bool money;
  final String? semanticLabel;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final items = widget.items;
    if (items.isEmpty) return SizedBox(height: widget.height);
    final staggerMs = 28.0 * items.length;
    return Semantics(
      label: widget.semanticLabel ?? 'Gráfico de barras',
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(builder: (context, box) {
          return MouseRegion(
            onHover: (e) {
              const pl = 44.0, pr = 8.0;
              final bw = (box.maxWidth - pl - pr) / items.length;
              final i = ((e.localPosition.dx - pl) / bw).floor();
              setState(() => _hover = i >= 0 && i < items.length ? i : null);
            },
            onExit: (_) => setState(() => _hover = null),
            child: Stack(children: [
              _Animated(
                duration: Duration(milliseconds: (900 + staggerMs).round()),
                dataKey: Object.hashAll(items.map((e) => e.value)),
                builder: (t) => CustomPaint(
                  size: Size.infinite,
                  painter: _BarPainter(items: items, t: t, totalMs: 900 + staggerMs, c: c, mono: widget.mono,
                      unit: widget.unit, hover: _hover),
                ),
              ),
              if (_hover != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '${items[_hover!].label}: ${widget.money ? formatCop(items[_hover!].value.round()) : formatThousands(items[_hover!].value.round())}${widget.unit}',
                        style: TextStyle(color: c.bg, fontSize: 12, fontFeatures: AureaText.tabular),
                      ),
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.items,
    required this.t,
    required this.totalMs,
    required this.c,
    required this.mono,
    required this.unit,
    this.hover,
  });
  final List<BarItem> items;
  final double t;
  final double totalMs;
  final AureaColors c;
  final bool mono;
  final String unit;
  final int? hover;

  @override
  void paint(Canvas canvas, Size size) {
    const pl = 44.0, pr = 8.0, pt = 12.0, pb = 30.0;
    final w = size.width, h = size.height;
    final iw = w - pl - pr, ih = h - pt - pb;
    final rawMax = items.fold<double>(0, (m, e) => math.max(m, e.value.toDouble())) * 1.15;
    final max = rawMax <= 0 ? 1.0 : rawMax;
    final bw = iw / items.length;
    final axis = TextStyle(fontSize: 10, color: c.muted, fontFamily: AureaFonts.sans().fontFamily);
    final grid = Paint()..color = c.line;
    for (var k = 0; k <= 4; k++) {
      final v = max / 4 * k;
      final yy = pt + ih - (v / max) * ih;
      _dashedLine(canvas, Offset(pl, yy), Offset(w - pr, yy), grid);
      final tp = _tp('${shortNumber(v)}$unit', axis);
      tp.paint(canvas, Offset(pl - 8 - tp.width, yy - 6));
    }
    final ms = t * totalMs;
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final k = Motion.gem.transform(((ms - i * 28) / 900).clamp(0.0, 1.0));
      final bh = (it.value / max) * ih * k;
      final x = pl + i * bw + bw * .2;
      final bwid = bw * .6;
      final color = it.color ?? (mono ? c.gold1 : c.pal[i % c.pal.length]);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, pt + ih - bh, bwid, bh), const Radius.circular(5)),
        Paint()..color = hover == null || hover == i ? color : color.withValues(alpha: .55),
      );
      final label = _tp(it.label, axis.copyWith(fontSize: 10.5));
      if (label.width <= bw + 6 || items.length <= 8) {
        label.paint(canvas, Offset(x + bwid / 2 - label.width / 2, h - 20));
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.t != t || old.hover != hover || old.items != items || old.c != c;
}

// ---------------------------------------------------------------- DONA

/// Anillo con segmentos separados, cifra central en serif y subtítulo con tracking.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.items, this.center = '', this.sub = '', this.size = 180, this.semanticLabel});
  final List<BarItem> items;
  final String center;
  final String sub;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Semantics(
      label: semanticLabel ?? 'Gráfico de anillo',
      child: SizedBox.square(
        dimension: size,
        child: _Animated(
          duration: Duration(milliseconds: 800 + 120 * items.length),
          dataKey: Object.hashAll(items.map((e) => e.value)),
          builder: (t) => CustomPaint(
            painter: _DonutPainter(items: items, t: t, c: c, n: items.length),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(center, style: context.at.d(26, height: 1)),
                const SizedBox(height: 4),
                Text(sub.toUpperCase(), style: TextStyle(fontSize: 9.5, letterSpacing: 1.5, color: c.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.items, required this.t, required this.c, required this.n});
  final List<BarItem> items;
  final double t;
  final AureaColors c;
  final int n;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 16;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: r);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20;
    canvas.drawCircle(center, r, stroke..color = c.surface2);
    final total = items.fold<num>(0, (a, e) => a + e.value);
    if (total <= 0) return;
    final circ = 2 * math.pi * r;
    final gap = 3 / r; // 3 px de separación
    var start = -math.pi / 2;
    final totalMs = t * (800 + 120 * n);
    for (var i = 0; i < items.length; i++) {
      final frac = items[i].value / total;
      final sweep = math.max(0.0, frac * 2 * math.pi - gap);
      final o = ((totalMs - i * 120) / 800).clamp(0.0, 1.0); // fade-in .8 s escalonado
      if (sweep > 0 && circ > 0) {
        canvas.drawArc(rect, start, sweep, false,
            stroke..color = (items[i].color ?? c.pal[i % c.pal.length]).withValues(alpha: o));
      }
      start += frac * 2 * math.pi;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.t != t || old.items != items || old.c != c;
}

/// Leyenda de la dona (`size-2.5 rounded-full` + etiqueta + valor).
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items, this.money = true});
  final List<BarItem> items;
  final bool money;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Column(spacing: 6, children: [
      for (var i = 0; i < items.length; i++)
        Row(spacing: 8, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: items[i].color ?? c.pal[i % c.pal.length], shape: BoxShape.circle),
          ),
          Expanded(child: Text(items[i].label, style: const TextStyle(fontSize: 14))),
          Text(money ? formatCop(items[i].value.round()) : formatThousands(items[i].value.round()),
              style: TextStyle(fontSize: 14, color: c.muted, fontFeatures: AureaText.tabular)),
        ]),
    ]);
  }
}

// ---------------------------------------------------------------- SPARKLINE

class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.width = 64, this.height = 26, this.color});
  final List<num> values;
  final double width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size(width, height),
          painter: _SparkPainter(values, color ?? context.au.gold1),
        ),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);
  final List<num> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final max = values.fold<double>(-double.infinity, (m, v) => math.max(m, v.toDouble())),
        min = values.fold<double>(double.infinity, (m, v) => math.min(m, v.toDouble()));
    final span = (max - min) == 0 ? 1 : max - min;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i / (values.length - 1) * size.width;
      final y = size.height - 3 - ((values[i] - min) / span) * (size.height - 6);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}
