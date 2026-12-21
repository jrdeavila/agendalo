import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/motion.dart';

/// Flujos paso a paso / navegación jerárquica.
CustomTransitionPage<T> sharedAxisPage<T>(
  GoRouterState state,
  Widget child, {
  SharedAxisTransitionType type = SharedAxisTransitionType.horizontal,
}) =>
    CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: Motion.long,
      reverseTransitionDuration: Motion.medium,
      transitionsBuilder: (context, a, s, child) => SharedAxisTransition(
        animation: a,
        secondaryAnimation: s,
        transitionType: type,
        fillColor: Theme.of(context).colorScheme.surface,
        child: child,
      ),
    );

/// Cambios entre secciones sin relación jerárquica (pestañas, login ↔ panel).
CustomTransitionPage<T> fadeThroughPage<T>(GoRouterState state, Widget child, {LocalKey? key}) => CustomTransitionPage<T>(
      key: key ?? state.pageKey,
      child: child,
      transitionDuration: Motion.long,
      transitionsBuilder: (context, a, s, child) => FadeThroughTransition(
        animation: a,
        secondaryAnimation: s,
        fillColor: Theme.of(context).colorScheme.surface,
        child: child,
      ),
    );
