import 'package:flutter/material.dart';

import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';
import 'aurea_icons.dart';
import 'feedback.dart';

enum ButtonKind { normal, gold, ghost }

/// `.btn` y variantes (`.btn-gold`, `.btn-ghost`, `.btn-sm`, `.btn-icon`).
class AureaButton extends StatefulWidget {
  const AureaButton({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.kind = ButtonKind.normal,
    this.small = false,
    this.loading = false,
    this.expand = false,
    this.tooltip,
    this.trailingIcon,
    this.foreground,
    this.badge,
  });

  const AureaButton.gold({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.small = false,
    this.loading = false,
    this.expand = false,
    this.tooltip,
    this.trailingIcon,
    this.foreground,
    this.badge,
  }) : kind = ButtonKind.gold;

  const AureaButton.icon(
    AI this.icon, {
    super.key,
    this.onPressed,
    this.kind = ButtonKind.normal,
    this.small = false,
    required String this.tooltip,
    this.foreground,
    this.badge,
  })  : label = null,
        loading = false,
        expand = false,
        trailingIcon = null;

  final String? label;
  final AI? icon;
  final AI? trailingIcon;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final bool small;
  final bool loading;
  final bool expand;
  final String? tooltip;
  final Color? foreground;
  final int? badge;

  @override
  State<AureaButton> createState() => _AureaButtonState();
}

class _AureaButtonState extends State<AureaButton> {
  bool _hover = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final enabled = widget.onPressed != null && !widget.loading;
    final gold = widget.kind == ButtonKind.gold;
    final ghost = widget.kind == ButtonKind.ghost;
    final iconOnly = widget.label == null;
    final hover = _hover && enabled;

    final fg = widget.foreground ?? (gold ? const Color(0xFF0B1F3A) : c.ink);
    final iconSize = widget.small ? 16.0 : 18.0;
    final radius = widget.small ? ARadius.btnSm : ARadius.btn;

    final padding = iconOnly
        ? EdgeInsets.all(widget.small ? 6 : 9)
        : widget.small
            ? const EdgeInsets.symmetric(horizontal: 11, vertical: 5.6)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 8.8);

    final children = <Widget>[
      if (widget.loading)
        SizedBox(width: iconSize, height: iconSize, child: const GoldSpinner(size: 16))
      else if (widget.icon != null)
        AIcon(widget.icon!, size: iconOnly ? 20 : iconSize, color: fg),
      if (widget.label != null)
        Flexible(
          child: Text(
            widget.label!,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: widget.small ? 12.8 : 14, color: fg, height: 1.25),
          ),
        ),
      if (widget.trailingIcon != null) AIcon(widget.trailingIcon!, size: iconSize, color: fg),
    ];

    // .btn-gold: gradiente de 5 paradas a 115°, tamaño 220 %; al hover se desplaza (0.9 s).
    Decoration decoration;
    if (gold) {
      decoration = BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD99F00).withValues(alpha: hover ? .45 : .35),
            blurRadius: hover ? 26 : 18,
            offset: Offset(0, hover ? 10 : 6),
          ),
        ],
      );
    } else {
      decoration = BoxDecoration(
        color: ghost ? (hover ? c.surface2 : Colors.transparent) : c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ghost ? Colors.transparent : (hover || _focused ? c.gold1 : c.lineStrong)),
        boxShadow: hover && !ghost ? c.shadow1 : null,
      );
    }

    Widget body = Padding(
      padding: padding,
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: children,
      ),
    );

    if (gold) {
      body = TweenAnimationBuilder<double>(
        tween: Tween(end: hover ? 1 : 0),
        duration: const Duration(milliseconds: 900),
        curve: Motion.gem,
        builder: (context, p, child) {
          final bx = -1 - p * 2.4;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment(bx, -.47),
                end: Alignment(bx + 4.4, .47),
                colors: c.goldStops,
                stops: const [0, .35, .52, .68, 1],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: .25)),
            ),
            child: child,
          );
        },
        child: body,
      );
    }

    Widget button = AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.gem,
      transform: Matrix4.identity()
        ..translateByDouble(0, hover && !_pressed ? -1 : 0, 0, 1)
        ..scaleByDouble(_pressed ? .98 : 1, _pressed ? .98 : 1, 1, 1),
      transformAlignment: Alignment.center,
      decoration: decoration,
      child: body,
    );

    if (widget.badge != null && widget.badge! > 0) {
      button = Stack(clipBehavior: Clip.none, children: [
        button,
        Positioned(
          top: -6,
          right: -6,
          child: Pop(
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.warn, borderRadius: BorderRadius.circular(99)),
              child: Text('${widget.badge}',
                  style: const TextStyle(color: Colors.white, fontSize: 10.4, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]);
    }

    button = Opacity(
      opacity: enabled || widget.loading ? 1 : .5,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed?.call())},
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: () => setState(() => _pressed = false),
          onTap: enabled ? widget.onPressed : null,
          child: Semantics(button: true, enabled: enabled, label: widget.label ?? widget.tooltip, child: button),
        ),
      ),
    );
    if (widget.tooltip != null) button = Tooltip(message: widget.tooltip!, child: button);
    return button;
  }
}
