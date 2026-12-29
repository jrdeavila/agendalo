import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../format/formatters.dart';
import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';
import 'aurea_icons.dart';

/// Opción seleccionable (servicios, extras, profesional, método de pago, hora…).
/// Seleccionada: fondo dorado suave, borde gold-1 y check; hover: borde line-strong.
class SelectTile extends StatefulWidget {
  const SelectTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.leading,
    this.dense = false,
    this.large = false,
    this.enabled = true,
  });

  final String label;
  final String? subtitle;
  final AI? icon;

  /// Foto o avatar antes del texto.
  final Widget? leading;
  final bool selected;
  final bool dense;

  /// Tarjeta amplia que ocupa todo el ancho (reserva pública).
  final bool large;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<SelectTile> createState() => _SelectTileState();
}

class _SelectTileState extends State<SelectTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final sel = widget.selected;
    return Opacity(
      opacity: widget.enabled ? 1 : .45,
      child: Semantics(
        button: true,
        selected: sel,
        label: widget.label,
        child: MouseRegion(
          cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.enabled ? widget.onTap : null,
            child: AnimatedContainer(
              duration: Motion.fast,
              curve: Motion.gem,
              transform: Matrix4.translationValues(0, _hover && widget.enabled && !sel ? -1 : 0, 0),
              padding: widget.large
                  ? const EdgeInsets.symmetric(horizontal: 20, vertical: 18)
                  : EdgeInsets.symmetric(horizontal: widget.dense ? 11 : 14, vertical: widget.dense ? 7 : 10),
              decoration: BoxDecoration(
                color: sel && c.isDark ? c.gold1.withValues(alpha: .16) : c.surface,
                borderRadius: BorderRadius.circular(ARadius.btn),
                border: Border.all(color: sel ? (c.isDark ? c.gold1 : c.ink) : (_hover ? c.lineStrong : c.line), width: sel ? 1.5 : 1),
                boxShadow: _hover && !sel ? c.shadow1 : null,
              ),
              child: Row(mainAxisSize: widget.large ? MainAxisSize.max : MainAxisSize.min, spacing: 8, children: [
                if (widget.leading != null) Padding(padding: const EdgeInsets.only(right: 6), child: widget.leading),
                if (widget.icon != null) AIcon(widget.icon!, size: 16, color: sel ? c.gold : c.muted),
                Flexible(
                  fit: widget.large ? FlexFit.tight : FlexFit.loose,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.label,
                        style: TextStyle(
                          fontSize: widget.large ? 18 : (widget.dense ? 13 : 14),
                          fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                          color: c.ink,
                          fontFeatures: AureaText.tabular,
                        )),
                    if (widget.subtitle != null)
                      Text(widget.subtitle!, style: TextStyle(fontSize: widget.large ? 14.5 : 12, color: c.muted, fontFeatures: AureaText.tabular)),
                  ]),
                ),
                AnimatedSwitcher(
                  duration: Motion.medium,
                  transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
                  child: sel ? AIcon(AI.check, key: const ValueKey(1), size: widget.large ? 22 : 16, color: c.gold) : const SizedBox(key: ValueKey(0)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Título de sección dentro de formularios (`.label`).
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.label, required this.child, this.trailing});
  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(child: Text(label.toUpperCase(), style: context.at.label)),
              ?trailing,
            ]),
          ),
          child,
        ]),
      );
}

/// Abre WhatsApp con un mensaje armado (wa.me, sin costo).
Future<bool> openWhatsApp(String e164Phone, String message) =>
    launchUrl(whatsappLink(e164Phone, message), mode: LaunchMode.externalApplication);
