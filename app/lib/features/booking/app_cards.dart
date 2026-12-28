import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/pwa/pwa.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import 'booking_repo.dart';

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

/// "Instala la app del negocio" y "Activa los avisos". Se oculta lo que no aplique.
class BusinessAppCard extends StatefulWidget {
  const BusinessAppCard({super.key, required this.business});
  final Business business;

  @override
  State<BusinessAppCard> createState() => _BusinessAppCardState();
}

class _BusinessAppCardState extends State<BusinessAppCard> {
  bool _subscribed = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    isPushSubscribed(widget.business.slug).then((v) {
      if (mounted) setState(() => _subscribed = v);
    });
  }

  Future<void> _enable() async {
    // Primero la suscripción: el permiso solo se puede pedir dentro del toque.
    final pending = subscribePush(widget.business.slug);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await savePushSubscription(widget.business.id, await pending);
      if (mounted) setState(() => _subscribed = true);
    } catch (e) {
      if (mounted) {
        setState(() => _message = pushPermission == 'denied'
            ? 'Bloqueaste los avisos. Actívalos en los ajustes del navegador.'
            : 'No pudimos activar los avisos. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _install() async {
    await installApp();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final muted = TextStyle(color: c.muted);
    final name = widget.business.name;
    final permission = pushPermission;
    final iosWithoutApp = isIosBrowser && !isStandaloneApp;
    // Sin sesión no hay a quién avisar.
    final canPush = permission != 'unsupported' && FirebaseAuth.instance.currentUser != null;
    if (!canInstallApp && !iosWithoutApp && !canPush) return const SizedBox.shrink();

    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Text('La app de $name', style: context.at.d(26, height: 1.1)),
        if (canInstallApp) ...[
          Text('Instálala para reservar y ver tus citas con un toque.', style: muted),
          AureaButton(icon: AI.plus, label: 'Instalar app de $name', expand: true, onPressed: _install),
        ],
        if (iosWithoutApp)
          Text(
            'En iPhone: toca Compartir y luego "Agregar a pantalla de inicio". '
            'Los avisos solo llegan desde la app instalada; entra allí con Google para ver esta cita.',
            style: muted,
          ),
        if (canPush && _subscribed)
          Text('✓ Avisos activados: te recordaremos tus citas confirmadas.', style: TextStyle(color: c.ok))
        else if (canPush)
          AureaButton.gold(icon: AI.bell, label: 'Activar avisos de mis citas', loading: _busy, expand: true, onPressed: _enable),
        if (_message != null) Text(_message!, style: TextStyle(color: c.bad)),
      ]),
    );
  }
}
