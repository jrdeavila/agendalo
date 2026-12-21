import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';

/// `.reveal` — sube 14 px y aparece en 600 ms, con retraso de i × 60 ms.
class Reveal extends StatefulWidget {
  const Reveal({super.key, this.index = 0, required this.child, this.distance = 14});
  final int index;
  final double distance;
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.reveal);
  late final _a = CurvedAnimation(parent: _c, curve: Motion.gem);

  @override
  void initState() {
    super.initState();
    Future.delayed(Motion.stagger * widget.index, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(offset: Offset(0, widget.distance * (1 - _a.value)), child: child),
      ),
      child: widget.child,
    );
  }
}

extension RevealX on Widget {
  Widget reveal([int i = 0]) => Reveal(index: i, child: this);
  Widget pop() => Pop(child: this);
}

/// `.pop` — scale .94 + translateY 8 → normal, 350 ms.
class Pop extends StatelessWidget {
  const Pop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.medium,
      curve: Motion.gem,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: Transform.scale(scale: .94 + .06 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}

/// `.view` — view-in: opacity 0, translateY 10, scale .995 → normal en 500 ms.
CustomTransitionPage<T> viewInPage<T>(GoRouterState state, Widget child, {LocalKey? key}) => CustomTransitionPage<T>(
      key: key ?? state.pageKey,
      child: child,
      transitionDuration: Motion.long,
      reverseTransitionDuration: Motion.short,
      transitionsBuilder: (context, a, s, child) {
        if (context.reduceMotion) return child;
        final t = CurvedAnimation(parent: a, curve: Motion.gem);
        return AnimatedBuilder(
          animation: t,
          builder: (context, child) => Opacity(
            opacity: t.value,
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - t.value)),
              child: Transform.scale(scale: .995 + .005 * t.value, child: child),
            ),
          ),
          child: child,
        );
      },
    );
