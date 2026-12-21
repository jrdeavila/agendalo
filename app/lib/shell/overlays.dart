import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ui/ui.dart';

// ------------------------------------------------------------------ TOASTS

final toastHostKey = GlobalKey<ToastHostState>();

/// Toast glass abajo a la derecha con ícono por tono (`.toast`).
void showToast(String message, {Tone tone = Tone.info}) => toastHostKey.currentState?.show(message, tone);

class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.bottomOffset});
  final double bottomOffset;

  @override
  State<ToastHost> createState() => ToastHostState();
}

class _Toast {
  _Toast(this.id, this.message, this.tone);
  final int id;
  final String message;
  final Tone tone;
}

class ToastHostState extends State<ToastHost> {
  final _toasts = <_Toast>[];
  var _seq = 0;

  void show(String message, Tone tone) {
    final t = _Toast(_seq++, message, tone);
    setState(() => _toasts.add(t));
    if (_toasts.length > 4) setState(() => _toasts.removeAt(0));
    Timer(kToastDuration, () {
      if (mounted) setState(() => _toasts.remove(t));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return Positioned(
      right: wide ? 24 : 16,
      left: wide ? null : 16,
      bottom: widget.bottomOffset,
      child: Semantics(
        liveRegion: true,
        child: SizedBox(
          width: wide ? 384 : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              for (final t in _toasts)
                _ToastIn(
                  key: ValueKey(t.id),
                  child: GlassPanel(
                    padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: AIcon(
                          switch (t.tone) {
                            Tone.ok => AI.check,
                            Tone.bad || Tone.warn => AI.alert,
                            _ => AI.bell,
                          },
                          color: c.toneColor(t.tone),
                        ),
                      ),
                      Expanded(child: Text(t.message, style: TextStyle(fontSize: 14, color: c.ink))),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// toast-in: translateY 16 + scale .96 → normal, 400 ms.
class _ToastIn extends StatelessWidget {
  const _ToastIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 400),
        curve: Motion.gem,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: Transform.scale(scale: .96 + .04 * t, child: child),
          ),
        ),
        child: child,
      );
}

// ------------------------------------------------------------------ DRAWER

/// Panel lateral derecho (`.drawer` slide-left 450 ms + `.backdrop`), máx. 576 px.
Future<T?> showSideDrawer<T>(BuildContext context, {required String eyebrow, required WidgetBuilder builder}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black.withValues(alpha: .45),
    transitionDuration: Motion.drawer,
    pageBuilder: (context, a, s) {
      final c = context.au;
      final w = MediaQuery.sizeOf(context).width;
      return Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: w < 576 ? w : 576,
          height: double.infinity,
          child: Material(
            color: c.bg,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: c.lineStrong)),
                boxShadow: c.shadow2,
              ),
              child: Column(children: [
                GlassPanel(
                  radius: 0,
                  border: false,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: SafeArea(
                    bottom: false,
                    child: Row(children: [
                      Eyebrow(eyebrow),
                      const Spacer(),
                      AureaButton.icon(AI.close, kind: ButtonKind.ghost, tooltip: 'Cerrar', onPressed: () => Navigator.pop(context)),
                    ]),
                  ),
                ),
                Divider(height: 1, color: c.line),
                Expanded(child: builder(context)),
              ]),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, a, s, child) {
      if (context.reduceMotion) return child;
      final t = CurvedAnimation(parent: a, curve: Motion.gem);
      return SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(t),
        child: child,
      );
    },
  );
}

// ------------------------------------------------------------------ MODAL

/// Modal centrado con aparición `.pop`.
Future<T?> showAureaModal<T>(
  BuildContext context, {
  String? eyebrow,
  required String title,
  required WidgetBuilder builder,
  double maxWidth = 520,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black.withValues(alpha: .5),
    transitionDuration: Motion.medium,
    pageBuilder: (context, a, s) {
      final c = context.au;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: MediaQuery.sizeOf(context).height * .92),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(ARadius.card),
                    border: Border.all(color: c.line),
                    boxShadow: c.shadow2,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (eyebrow != null) Eyebrow(eyebrow),
                            Text(title, style: context.at.d(28)),
                          ]),
                        ),
                        AureaButton.icon(AI.close, kind: ButtonKind.ghost, tooltip: 'Cerrar', onPressed: () => Navigator.pop(context)),
                      ]),
                    ),
                    Flexible(child: builder(context)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, a, s, child) {
      if (context.reduceMotion) return child;
      final t = CurvedAnimation(parent: a, curve: Motion.gem);
      return FadeTransition(
        opacity: t,
        child: AnimatedBuilder(
          animation: t,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, 8 * (1 - t.value)),
            child: Transform.scale(scale: .94 + .06 * t.value, child: child),
          ),
          child: child,
        ),
      );
    },
  );
}

/// Cuerpo estándar de modal: contenido desplazable + barra de acciones.
class ModalBody extends StatelessWidget {
  const ModalBody({super.key, required this.child, this.actions = const []});
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Flexible(
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 16), child: child),
      ),
      if (actions.isNotEmpty)
        Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: context.au.line))),
          child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
        ),
    ]);
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmar',
  bool danger = false,
}) async {
  final r = await showAureaModal<bool>(
    context,
    title: title,
    maxWidth: 440,
    builder: (context) => ModalBody(
      actions: [
        AureaButton(label: 'Volver', onPressed: () => Navigator.pop(context, false)),
        danger
            ? AureaButton(label: confirmLabel, foreground: context.au.bad, onPressed: () => Navigator.pop(context, true))
            : AureaButton.gold(label: confirmLabel, onPressed: () => Navigator.pop(context, true)),
      ],
      child: Text(message, style: TextStyle(color: context.au.ink2)),
    ),
  );
  return r ?? false;
}
