import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/aurea_tokens.dart';
import 'aurea_icons.dart';
import 'buttons.dart';
import 'decor.dart';
import 'feedback.dart';
import 'surfaces.dart';

/// Estado de carga: esqueletos con la grilla del mockup (4 KPIs, panel 2/3 + 1/3, bloque).
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return const Column(spacing: 12, children: [Skeleton(height: 56), Skeleton(height: 56), Skeleton(height: 56)]);
    }
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 900;
      return Semantics(
        liveRegion: true,
        label: 'Cargando…',
        child: Column(spacing: 16, children: [
          GridView.count(
            crossAxisCount: wide ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 2.2,
            children: List.generate(4, (_) => const Skeleton(height: 112)),
          ),
          if (wide)
            const Row(spacing: 16, children: [
              Expanded(flex: 2, child: Skeleton(height: 288)),
              Expanded(child: Skeleton(height: 288)),
            ])
          else
            const Skeleton(height: 288),
          const Skeleton(height: 160),
        ]),
      );
    });
  }
}

/// Estado vacío: círculo con gema que destella, título serif y acción dorada.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    this.title = 'Aún no hay nada por aquí',
    this.message = 'Cuando registres información en este módulo, la verás aquí.',
    this.actionLabel,
    this.onAction,
    this.icon = AI.sparkle,
    this.card = true,
  });
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AI icon;
  final bool card;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final content = Column(mainAxisSize: MainAxisSize.min, children: [
      Sparkle(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: c.surface2, shape: BoxShape.circle, border: Border.all(color: c.line)),
          alignment: Alignment.center,
          child: AIcon(icon, size: 26, color: c.gold),
        ),
      ),
      const SizedBox(height: 16),
      Text(title, textAlign: TextAlign.center, style: context.at.d(30, weight: FontWeight.w500)),
      const SizedBox(height: 4),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Text(message, textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
      ),
      if (actionLabel != null) ...[
        const SizedBox(height: 20),
        AureaButton.gold(label: actionLabel, icon: AI.plus, onPressed: onAction),
      ],
    ]);
    if (!card) return Padding(padding: const EdgeInsets.all(24), child: Center(child: content));
    return Pop(child: AureaCard(padding: const EdgeInsets.all(48), child: Center(child: content)));
  }
}

/// Estado de error: borde --bad, ícono de alerta y "Reintentar".
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.error, this.onRetry});
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Pop(
      child: AureaCard(
        padding: const EdgeInsets.all(48),
        borderColor: c.bad,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: c.badBg, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AIcon(AI.alert, size: 26, color: c.bad),
            ),
            const SizedBox(height: 16),
            Text('No pudimos cargar esta información',
                textAlign: TextAlign.center, style: context.at.d(30, weight: FontWeight.w500)),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(
                'Revisa tu conexión e inténtalo de nuevo. Tus datos están a salvo.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text('$error', textAlign: TextAlign.center, maxLines: 3, style: TextStyle(color: c.muted, fontSize: 11)),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              AureaButton.gold(label: 'Reintentar', icon: AI.refresh, onPressed: onRetry),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Aplica los estados (carga / error / vacío / datos) a cualquier AsyncValue.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    this.isEmpty,
    this.empty,
    this.loading,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final bool Function(T data)? isEmpty;
  final Widget? empty;
  final Widget? loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return switch (value) {
      AsyncData(:final value) when isEmpty?.call(value) ?? false => empty ?? const EmptyView(),
      AsyncData(:final value) => data(value),
      AsyncError(:final error) => ErrorView(error: error, onRetry: onRetry),
      _ => loading ?? const LoadingView(),
    };
  }
}
