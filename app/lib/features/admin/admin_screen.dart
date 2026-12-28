import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/session.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';
import 'admin_providers.dart';

/// Estados de un negocio en la plataforma.
(String, Tone) bizStatus(Business b) => switch (b.status) {
      'active' => ('Activo', Tone.ok),
      'suspended' => ('Suspendido', Tone.bad),
      _ when b.trialExpired() => ('Prueba vencida', Tone.warn),
      _ => ('En prueba · ${b.trialDaysLeft()} d', Tone.gold),
    };

/// /admin: panel del super-admin. Las reglas son la barrera real; esto solo oculta la pantalla.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _search = TextEditingController();
  String _filter = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(isPlatformAdminProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AureaBackground(
        child: Stack(children: [
          Positioned.fill(
            child: switch (admin) {
              AsyncData(value: true) => PageFrame(child: _content(context)),
              AsyncData() => PageFrame(
                  child: EmptyView(
                    icon: AI.lock,
                    title: 'No tienes acceso',
                    message: 'Esta sección es solo para la administración de la plataforma.',
                    actionLabel: 'Volver',
                    onAction: () => context.go('/panel'),
                  ),
                ),
              AsyncError(:final error) => PageFrame(child: ErrorView(error: error, onRetry: () => ref.invalidate(isPlatformAdminProvider))),
              _ => const PageFrame(child: LoadingView()),
            },
          ),
          ToastHost(key: toastHostKey, bottomOffset: 24),
        ]),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final c = context.au;
    final bp = Bp.of(context);
    final async = ref.watch(adminBusinessesProvider);
    final all = async.value ?? const <Business>[];
    int count(String s) => all.where((b) => b.status == s).length;
    final hasBusiness = ref.watch(currentBizIdProvider) != null;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      Row(spacing: 12, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Eyebrow('Super-admin'),
            Text('Negocios', style: context.at.d(36, height: 1.15)),
            Text(FirebaseAuth.instance.currentUser?.email ?? '', style: TextStyle(color: c.muted, fontSize: 13)),
          ]),
        ),
        if (hasBusiness) AureaButton(label: 'Mi negocio', onPressed: () => context.go('/panel')),
        AureaButton.icon(AI.logout, tooltip: 'Salir', onPressed: () => FirebaseAuth.instance.signOut()),
      ]),
      GridCols(cols: bp.pick(2, lg: 4), children: [
        StatTile(label: 'Registrados', value: all.length, icon: AI.store),
        StatTile(label: 'En prueba', value: count('trial'), icon: AI.clock),
        StatTile(label: 'Activos', value: count('active'), icon: AI.check),
        StatTile(label: 'Suspendidos', value: count('suspended'), icon: AI.lock),
      ]),
      GlowTextField(label: 'Buscar por nombre o link', icon: AI.search, controller: _search, onChanged: (_) => setState(() {})),
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedTabs<String>(
          tabs: const [('all', 'Todos'), ('trial', 'En prueba'), ('active', 'Activos'), ('suspended', 'Suspendidos')],
          value: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
      ),
      AsyncValueView<List<Business>>(
        value: async,
        onRetry: () => ref.invalidate(adminBusinessesProvider),
        isEmpty: (l) => l.isEmpty,
        empty: const EmptyView(icon: AI.store, title: 'Aún no hay negocios', message: 'Aparecerán aquí cuando alguien registre el suyo.'),
        data: (list) {
          final q = _search.text.trim().toLowerCase();
          final shown = list
              .where((b) => _filter == 'all' || b.status == _filter)
              .where((b) => b.name.toLowerCase().contains(q) || b.slug.contains(q))
              .toList();
          if (shown.isEmpty) return Text('Ningún negocio coincide.', style: TextStyle(color: c.muted));
          return GridCols(
            cols: bp.pick(1, md: 2, xl: 3),
            gap: 20,
            children: [for (final b in shown) _BusinessCard(key: ValueKey(b.id), biz: b)],
          );
        },
      ),
    ]);
  }
}

class _BusinessCard extends ConsumerWidget {
  const _BusinessCard({super.key, required this.biz});
  final Business biz;

  Future<void> _change(BuildContext context, Business biz, String status) async {
    final suspend = status == 'suspended';
    final ok = await showAureaModal<bool>(
      context,
      eyebrow: biz.name,
      title: suspend ? '¿Suspender este negocio?' : '¿Activar este negocio?',
      builder: (context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(suspend
            ? 'Su equipo no podrá usar el panel y no recibirá reservas en línea. Sus datos se conservan.'
            : 'El negocio podrá usar el panel con normalidad.'),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 8, children: [
          AureaButton(label: 'Cancelar', kind: ButtonKind.ghost, onPressed: () => Navigator.pop(context, false)),
          AureaButton.gold(label: suspend ? 'Suspender' : 'Activar', onPressed: () => Navigator.pop(context, true)),
        ]),
      ]),
    );
    if (ok != true) return;
    try {
      await setBusinessStatus(biz.id, status);
      showToast(suspend ? '${biz.name} quedó suspendido' : '${biz.name} quedó activo', tone: Tone.ok);
    } catch (_) {
      showToast('No pudimos cambiar el estado', tone: Tone.bad);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final owner = ref.watch(adminOwnerProvider(biz.id)).value;
    final (label, tone) = bizStatus(biz);
    final muted = TextStyle(color: c.muted, fontSize: 13);

    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          Expanded(child: Text(biz.name, style: context.at.d(24, height: 1.1))),
          StatusChip(label, tone: tone),
        ]),
        Text('/n/${biz.slug} · ${biz.category}', style: muted),
        if (owner != null) Text('${owner.name} · ${owner.email}', style: const TextStyle(fontSize: 13)),
        if (biz.whatsapp != null) Text(biz.whatsapp!, style: muted),
        if (biz.address != null) Text(biz.address!, style: muted),
        if (biz.createdAt case final d?) Text('Registrado el ${d.day}/${d.month}/${d.year}', style: muted),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 8, children: [
          if (biz.status != 'suspended')
            AureaButton(label: 'Suspender', small: true, foreground: c.bad, onPressed: () => _change(context, biz, 'suspended')),
          if (biz.status != 'active')
            AureaButton.gold(
              label: biz.status == 'suspended' ? 'Reactivar' : 'Activar',
              small: true,
              onPressed: () => _change(context, biz, 'active'),
            ),
        ]),
      ]),
    );
  }
}
