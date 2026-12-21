import 'package:flutter/widgets.dart';

/// Puntos de corte del mockup (Tailwind): sm 600 · md 768 · lg 1024 · xl 1280 (ancho de la ventana).
class Bp {
  Bp._(this.width);
  factory Bp.of(BuildContext context) => Bp._(MediaQuery.sizeOf(context).width);
  final double width;
  bool get sm => width >= 600;
  bool get md => width >= 768;
  bool get lg => width >= 1024;
  bool get xl => width >= 1280;

  T pick<T>(T base, {T? sm, T? md, T? lg, T? xl}) {
    if (this.xl && xl != null) return xl;
    if (this.lg && lg != null) return lg;
    if (this.md && md != null) return md;
    if (this.sm && sm != null) return sm;
    return base;
  }
}

/// Fila `grid lg:grid-cols-3` con un panel de 2/3 y otro de 1/3 (apilados en pantallas pequeñas).
class SplitRow extends StatelessWidget {
  const SplitRow({super.key, required this.left, required this.right, this.leftFlex = 2, this.rightFlex = 1, this.gap = 24, this.breakAt = 1024});
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  final double breakAt;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < breakAt) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [left, right]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: gap, children: [
      Expanded(flex: leftFlex, child: left),
      Expanded(flex: rightFlex, child: right),
    ]);
  }
}

/// Grilla de columnas iguales (`grid grid-cols-N gap-4`), N según el ancho disponible.
class GridCols extends StatelessWidget {
  const GridCols({super.key, required this.cols, required this.children, this.gap = 16});
  final int cols;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final c in children) SizedBox(width: w, child: c),
      ]);
    });
  }
}
