import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pwa/pwa.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import 'booking_repo.dart';

/// Lo que el navegador permite con los avisos (se sustituye en las pruebas).
class PushApi {
  const PushApi();
  String get permission => pushPermission;
  bool get iosWithoutApp => isIosBrowser && !isStandaloneApp;
  bool get isAndroid => isAndroidBrowser;
  Future<bool> isSubscribed(String slug) => isPushSubscribed(slug);

  /// Llamar directamente desde el toque: el permiso solo se puede pedir así.
  Future<void> enable(Business business) {
    final subscription = subscribePush(business.slug);
    return subscription.then((s) async {
      await savePushSubscription(business.id, s);
      if (!isAndroid) return;
      try {
        await showPushWelcome(business.slug, '${business.name} · avisos activados',
            'Mantén presionado este aviso para que los próximos salgan flotantes.');
      } catch (_) {
        // La suscripción ya quedó guardada: la bienvenida es opcional.
      }
    });
  }
}

final pushApiProvider = Provider<PushApi>((ref) => const PushApi());

enum _PushState { ask, on, denied, iosInstall, unsupported }

/// Invitación a activar los avisos, antes de que salga el permiso del navegador:
/// explica para qué son y qué hacer cuando el celular no los permite.
class NotificationPrompt extends ConsumerStatefulWidget {
  const NotificationPrompt({super.key, required this.business, this.onDismiss});
  final Business business;

  /// Si se pasa, se ofrece "Ahora no" y "Listo" (hoja emergente).
  final VoidCallback? onDismiss;

  @override
  ConsumerState<NotificationPrompt> createState() => _NotificationPromptState();
}

class _NotificationPromptState extends ConsumerState<NotificationPrompt> {
  bool _subscribed = false;
  bool _busy = false;
  bool _failed = false;

  PushApi get _api => ref.read(pushApiProvider);

  @override
  void initState() {
    super.initState();
    _api.isSubscribed(widget.business.slug).then((v) {
      if (mounted) setState(() => _subscribed = v);
    });
  }

  _PushState get _state {
    if (_subscribed) return _PushState.on;
    if (_api.iosWithoutApp) return _PushState.iosInstall;
    return switch (_api.permission) {
      'unsupported' => _PushState.unsupported,
      'denied' => _PushState.denied,
      _ => _PushState.ask,
    };
  }

  Future<void> _enable() async {
    final pending = _api.enable(widget.business);
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await pending;
      if (mounted) setState(() => _subscribed = true);
    } catch (_) {
      // Si lo bloquearon, el estado pasa a "denied" y muestra cómo arreglarlo.
      if (mounted) setState(() => _failed = _api.permission != 'denied');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final muted = TextStyle(color: c.muted, fontSize: 15, height: 1.45);
    final name = widget.business.name;
    final state = _state;
    final (title, message) = switch (state) {
      _PushState.ask => ('¿Te avisamos antes de tu cita?', 'Así no se te pasa. $name te escribe solo sobre tus citas.'),
      _PushState.on => ('¡Listo! Te avisaremos', 'Cuando $name confirme tu cita, te recordaremos en este celular.'),
      _PushState.denied => ('Los avisos están bloqueados', 'Tu navegador recuerda que dijiste que no. Puedes cambiarlo:'),
      _PushState.iosInstall => ('Para recibir avisos en iPhone', 'Apple solo los permite desde la app en tu pantalla de inicio:'),
      _PushState.unsupported => (
          'Este navegador no permite avisos',
          'Si abriste el enlace desde Instagram o WhatsApp, ábrelo en Chrome o Safari.',
        ),
    };

    return AnimatedSize(
      duration: context.reduceMotion ? Duration.zero : Motion.medium,
      curve: Motion.gem,
      alignment: Alignment.topCenter,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Center(child: _Bell(key: ValueKey(state), done: state == _PushState.on)),
        Text(title, textAlign: TextAlign.center, style: context.at.d(30, height: 1.1)),
        Text(message, textAlign: TextAlign.center, style: muted),
        if (state == _PushState.ask) ...const [
          _Point(AI.calendar, 'Un día antes', 'para que organices tu tiempo'),
          _Point(AI.clock, '2 horas antes', 'para que llegues sin correr'),
          _Point(AI.repeat, 'Cuando te toque volver', 'sin insistir'),
        ],
        if (state == _PushState.on && _api.isAndroid) ...[
          Text('¿Quieres que salgan flotantes? Actívalo en tu celular:', textAlign: TextAlign.center, style: muted),
          const _Point(AI.bell, '1. Mantén presionado el aviso', 'que te acabamos de enviar y toca Configuración'),
          const _Point(AI.check, '2. Activa «Mostrar como emergente»', 'o «Notificaciones flotantes», según tu celular'),
        ],
        if (state == _PushState.denied) ...const [
          _Point(AI.alert, '1. Toca el candado', 'junto a la dirección de la página'),
          _Point(AI.bell, '2. Permisos → Notificaciones', 'elige "Permitir" y recarga'),
        ],
        if (state == _PushState.iosInstall) ...const [
          _Point(AI.send, '1. Toca Compartir', 'en la barra de Safari'),
          _Point(AI.plus, '2. Agregar a pantalla de inicio', 'y abre la app desde allí'),
          _Point(AI.user, '3. Entra con Google', 'para ver esta misma cita'),
        ],
        if (_failed)
          Text('No pudimos activar los avisos. Revisa tu conexión e inténtalo de nuevo.',
              textAlign: TextAlign.center, style: TextStyle(color: c.bad)),
        if (state == _PushState.ask) ...[
          AureaButton.gold(icon: AI.bell, label: 'Sí, avísame', loading: _busy, expand: true, onPressed: _enable),
          Text('Tu celular te pedirá permiso: toca "Permitir".', textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12.5)),
        ],
        if (widget.onDismiss != null)
          TextButton(onPressed: widget.onDismiss, child: Text(state == _PushState.ask ? 'Ahora no' : 'Entendido')),
      ]),
    );
  }
}

/// Campana dorada que suena una vez al aparecer (o un check al quedar activos).
class _Bell extends StatelessWidget {
  const _Bell({super.key, required this.done});
  final bool done;

  @override
  Widget build(BuildContext context) {
    final badge = GoldBadge(size: 72, radius: 36, icon: done ? AI.check : AI.bell);
    if (context.reduceMotion) return badge;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1400),
      builder: (context, t, child) => Transform.rotate(
        angle: done ? 0 : math.sin(t * math.pi * 8) * .28 * (1 - t),
        alignment: Alignment.topCenter,
        child: child,
      ),
      child: Sparkle(child: badge),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.detail);
  final AI icon;
  final String title, detail;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Tile(
      child: Row(spacing: 12, children: [
        AIcon(icon, size: 20, color: c.gold),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '$title ', style: const TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(text: detail, style: TextStyle(color: c.muted)),
          ])),
        ),
      ]),
    );
  }
}

/// Hoja emergente que se muestra al terminar la reserva, si aún hay algo que activar.
Future<void> offerNotifications(BuildContext context, WidgetRef ref, Business business) async {
  final api = ref.read(pushApiProvider);
  if (!api.iosWithoutApp && api.permission != 'default') return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.au.surface,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
        child: NotificationPrompt(business: business, onDismiss: () => Navigator.pop(sheet)),
      ),
    ),
  );
}
