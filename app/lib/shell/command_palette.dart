import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format/dates.dart';
import '../core/format/formatters.dart';
import '../core/ui/ui.dart';
import '../data/repos/appointments_repo.dart';
import '../data/repos/catalog_repo.dart';
import '../data/repos/clients_repo.dart';
import '../data/session.dart';
import '../features/agenda/appointment_forms.dart';
import '../features/clients/client_forms.dart';
import 'nav_config.dart';
import 'theme_mode.dart';

class PaletteItem {
  const PaletteItem(this.kind, this.label, this.icon, this.run);
  final String kind;
  final String label;
  final AI icon;
  final void Function() run;
}

/// Ctrl K: busca clientes, citas de hoy, servicios y acciones.
Future<void> showCommandPalette(BuildContext context, WidgetRef ref) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black.withValues(alpha: .45),
    transitionDuration: Motion.medium,
    pageBuilder: (dialogContext, a, s) => _Palette(hostContext: context),
    transitionBuilder: (context, a, s, child) =>
        context.reduceMotion ? child : FadeTransition(opacity: a, child: child),
  );
}

class _Palette extends ConsumerStatefulWidget {
  const _Palette({required this.hostContext});
  final BuildContext hostContext;

  @override
  ConsumerState<_Palette> createState() => _PaletteState();
}

class _PaletteState extends ConsumerState<_Palette> {
  final _q = TextEditingController();
  var _idx = 0;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  List<PaletteItem> _items() {
    final host = widget.hostContext;
    final owner = ref.read(membershipProvider).value?.isOwner ?? false;
    final q = _q.text.trim().toLowerCase();
    bool match(String s) => q.isEmpty || s.toLowerCase().contains(q);

    final items = <PaletteItem>[
      PaletteItem('Acción', 'Nueva cita', AI.plus, () => openNewAppointment(host, ref)),
      PaletteItem('Acción', 'Nuevo cliente', AI.userplus, () => openNewClient(host, ref)),
      PaletteItem('Acción', 'Cambiar tema', AI.moon, () => ref.read(themeModeProvider.notifier).toggle()),
      for (final m in modulesFor(owner: owner)) PaletteItem('Módulo', 'Ir a ${m.label}', m.icon, () => host.go(m.path)),
    ].where((i) => match(i.label)).toList();

    if (q.isNotEmpty) {
      final clients = ref.read(clientsProvider).value ?? const [];
      items.addAll(clients
          .where((c) => match(c.name) || c.phone.contains(q))
          .take(6)
          .map((c) => PaletteItem('Cliente', c.name, AI.user, () => host.go('/panel/clientes?id=${c.id}'))));
      final today = ref.read(todayAppointmentsProvider).value ?? const [];
      items.addAll(today.where((a) => match(a.clientName) || match(a.servicesLabel)).take(5).map((a) => PaletteItem(
          'Cita', '${formatHour(a.start)} · ${a.clientName} · ${a.servicesLabel}', AI.calendar, () => host.go('/panel/agenda?appt=${a.id}'))));
      final services = ref.read(servicesProvider).value ?? const [];
      items.addAll(services
          .where((s) => match(s.name))
          .take(4)
          .map((s) => PaletteItem('Servicio', '${s.name} · ${formatCop(s.price)}', AI.scissors, () => host.go('/panel/servicios'))));
    }
    return items;
  }

  void _run(PaletteItem it) {
    Navigator.pop(context);
    it.run();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final items = _items();
    if (_idx >= items.length) _idx = items.isEmpty ? 0 : items.length - 1;

    return SafeArea(
      child: Align(
        alignment: const Alignment(0, -1),
        child: Padding(
          padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .12, left: 16, right: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 576),
            child: Pop(
              child: Material(
                type: MaterialType.transparency,
                child: GlassPanel(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                      child: Row(spacing: 12, children: [
                        AIcon(AI.search, color: c.gold),
                        Expanded(
                          child: Focus(
                            onKeyEvent: (node, e) {
                              if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
                              if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
                                setState(() => _idx = (_idx + 1).clamp(0, items.length - 1));
                                return KeyEventResult.handled;
                              }
                              if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
                                setState(() => _idx = (_idx - 1).clamp(0, items.length - 1));
                                return KeyEventResult.handled;
                              }
                              if (e.logicalKey == LogicalKeyboardKey.enter && items.isNotEmpty) {
                                _run(items[_idx]);
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: _q,
                              autofocus: true,
                              onChanged: (_) => setState(() => _idx = 0),
                              style: TextStyle(fontSize: 15, color: c.ink),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Busca clientes, citas, servicios o acciones…',
                                hintStyle: TextStyle(color: c.muted),
                                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        ),
                        const Kbd('Esc'),
                      ]),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .5),
                      child: items.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text('Sin resultados para «${_q.text}»',
                                  textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(8),
                              itemCount: items.length,
                              itemBuilder: (context, i) {
                                final it = items[i];
                                final sel = i == _idx;
                                return MouseRegion(
                                  onEnter: (_) => setState(() => _idx = i),
                                  child: NavItem(
                                    icon: it.icon,
                                    label: it.label,
                                    selected: false,
                                    onTap: () => _run(it),
                                    trailing: StatusChip(it.kind, dot: false),
                                    leading: sel
                                        ? Container(width: 3, height: 18, decoration: BoxDecoration(color: c.gold1, borderRadius: BorderRadius.circular(3)))
                                        : null,
                                  ),
                                );
                              },
                            ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
