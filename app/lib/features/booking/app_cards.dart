import 'package:flutter/material.dart';

import '../../core/pwa/pwa.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import 'notification_prompt.dart';

/// Botón de Google con su estado y errores (reserva y "Mis citas").
class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key, required this.onContinue, required this.errorMessage});
  final Future<void> Function() onContinue;
  final String? Function(Object) errorMessage;

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool _busy = false;
  String? _error;

  Future<void> _run() async {
    // La ventana de Google solo abre si no hay esperas antes de llamarla.
    final pending = widget.onContinue();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await pending;
    } catch (e) {
      if (mounted) setState(() => _error = widget.errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        AureaButton(label: 'Continuar con Google', loading: _busy, expand: true, onPressed: _run),
        if (_error != null) Text(_error!, style: TextStyle(color: context.au.bad)),
      ]);
}

/// Instalar la app del negocio y activar sus avisos.
class BusinessAppCard extends StatefulWidget {
  const BusinessAppCard({super.key, required this.business});
  final Business business;

  @override
  State<BusinessAppCard> createState() => _BusinessAppCardState();
}

class _BusinessAppCardState extends State<BusinessAppCard> {
  Future<void> _install() async {
    await installApp();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => AureaCard(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          NotificationPrompt(business: widget.business),
          if (canInstallApp) AureaButton(icon: AI.plus, label: 'Instalar app de ${widget.business.name}', expand: true, onPressed: _install),
        ]),
      );
}
