import 'package:flutter/material.dart';

import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';

/// Barra de progreso "líquida" para formularios por pasos:
/// el relleno fluye con curva emphasized y los puntos de cada paso "saltan" al completarse.
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, required this.total, this.labels});

  final int step; // 0-based
  final int total;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final target = total <= 1 ? 1.0 : step / (total - 1);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 28,
        child: LayoutBuilder(builder: (context, box) {
          return TweenAnimationBuilder<double>(
            tween: Tween(end: target),
            duration: Motion.long,
            curve: Motion.emphasized,
            builder: (context, v, _) {
              return Stack(alignment: Alignment.centerLeft, children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.line),
                  ),
                ),
                Container(
                  height: 8,
                  width: (box.maxWidth * v).clamp(8, box.maxWidth),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: c.goldStops, stops: const [0, .35, .52, .68, 1]),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [BoxShadow(color: Color(0x59B98A2C), blurRadius: 12)],
                  ),
                ),
                for (var i = 0; i < total; i++)
                  Positioned(
                    left: (box.maxWidth - 28) * (total <= 1 ? 0 : i / (total - 1)),
                    child: _Dot(done: i <= step, current: i == step, index: i),
                  ),
              ]);
            },
          );
        }),
      ),
      if (labels != null) ...[
        const SizedBox(height: Space.sm),
        Row(children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: Motion.medium,
                textAlign: i == 0 ? TextAlign.left : (i == total - 1 ? TextAlign.right : TextAlign.center),
                style: context.at.label.copyWith(
                  color: i <= step ? c.gold : c.muted,
                  fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
                ),
                child: Text(labels![i]),
              ),
            ),
        ]),
      ],
    ]);
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.current, required this.index});
  final bool done;
  final bool current;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    const onGold = Color(0xFF2A1D05);
    return AnimatedScale(
      scale: current ? 1.15 : 1.0,
      duration: Motion.medium,
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.emphasized,
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? null : c.surface2,
          gradient: done ? LinearGradient(colors: c.goldStops, stops: const [0, .35, .52, .68, 1]) : null,
          border: Border.all(color: c.surface, width: 3),
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: Motion.short,
          child: done && !current
              ? Icon(Icons.check_rounded, key: const ValueKey('c'), size: 14, color: onGold)
              : Text('${index + 1}',
                  key: const ValueKey('n'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: done ? onGold : c.muted,
                  )),
        ),
      ),
    );
  }
}
