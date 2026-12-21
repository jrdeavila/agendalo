import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/repos/clients_repo.dart';
import '../../data/session.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';
import '../agenda/appointment_forms.dart';
import 'client_forms.dart';

Tone tierTone(String t) => switch (t) { 'VIP' => Tone.gold, 'Nuevo' => Tone.info, _ => Tone.ok };

/// Clientes: port de views/04-customers.html (lista + ficha 360°).
class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key, this.selectedId});
  final String? selectedId;

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  final _q = TextEditingController();
  String _filter = 'todos';

  @override
  void initState() {
    super.initState();
    _q.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _select(String? id) => context.go(id == null ? '/panel/clientes' : '/panel/clientes?id=$id');

  @override
  Widget build(BuildContext context) {
    final wide = Bp.of(context).lg;
    final async = ref.watch(clientsProvider);
    final id = widget.selectedId;

    return PageFrame(
      child: AsyncValueView<List<Client>>(
        value: async,
        onRetry: () => ref.invalidate(clientsProvider),
        isEmpty: (l) => l.isEmpty,
        empty: EmptyView(
          icon: AI.users,
          title: 'Aún no tienes clientes',
          message: 'Se crean solos al agendar una cita, o puedes agregarlos tú.',
          actionLabel: 'Nuevo cliente',
          onAction: () => openNewClient(context, ref),
        ),
        data: (all) {
          final selected = all.where((c) => c.id == id).firstOrNull;
          final list = _list(all);
          if (!wide) {
            return AnimatedSwitcher(
              duration: Motion.long,
              child: selected == null
                  ? list
                  : Column(key: ValueKey(selected.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AureaButton(icon: AI.chevleft, label: 'Clientes', kind: ButtonKind.ghost, onPressed: () => _select(null)),
                      ),
                      const SizedBox(height: 12),
                      ClientDetail(client: selected),
                    ]),
            );
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 24, children: [
            SizedBox(width: 380, child: list),
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.long,
                switchInCurve: Motion.gem,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(position: Tween(begin: const Offset(.02, 0), end: Offset.zero).animate(a), child: child),
                ),
                child: selected == null
                    ? const EmptyView(
                        key: ValueKey('none'),
                        icon: AI.user,
                        title: 'Elige un cliente',
                        message: 'Verás su historial, cuánto ha gastado y cuándo le toca volver.',
                      )
                    : ClientDetail(key: ValueKey(selected.id), client: selected),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _list(List<Client> all) {
    final c = context.au;
    final q = _q.text.trim().toLowerCase();
    final filtered = all.where((x) {
      if (q.isNotEmpty && !x.name.toLowerCase().contains(q) && !x.phone.contains(q.replaceAll(' ', ''))) return false;
      return switch (_filter) {
        'vip' => x.tier == 'VIP',
        'nuevos' => x.tier == 'Nuevo',
        'recordar' => x.nextSuggestedAt != null && !x.nextSuggestedAt!.isAfter(DateTime.now()) && !x.rebookReminderSent,
        _ => true,
      };
    }).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(spacing: 8, children: [
        Expanded(child: GlowTextField(label: 'Buscar', icon: AI.search, controller: _q, hint: 'Nombre o celular')),
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: AureaButton.gold(icon: AI.userplus, tooltip: 'Nuevo cliente', onPressed: () => openNewClient(context, ref)),
        ),
      ]).reveal(0),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedTabs<String>(
          tabs: const [('todos', 'Todos'), ('vip', 'VIP'), ('nuevos', 'Nuevos'), ('recordar', 'Por recordar')],
          value: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
      ).reveal(1),
      const SizedBox(height: 12),
      Text('${filtered.length} de ${all.length} clientes', style: TextStyle(fontSize: 12, color: c.muted)),
      const SizedBox(height: 8),
      if (filtered.isEmpty)
        const EmptyView(icon: AI.search, title: 'Sin resultados', message: 'Prueba con otro nombre o número.')
      else
        AureaCard(
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            for (final (i, x) in filtered.take(80).indexed)
              NavItem(
                leading: InitialsAvatar(x.name, size: 36),
                icon: null,
                label: x.name,
                subtitle: '${x.visitCount} ${x.visitCount == 1 ? 'visita' : 'visitas'} · '
                    '${x.lastVisitAt == null ? 'sin visitas' : 'última ${formatShortDate(x.lastVisitAt!)}'}',
                selected: x.id == widget.selectedId,
                onTap: () => _select(x.id),
                trailing: StatusChip(x.tier, tone: tierTone(x.tier)),
              ).reveal(i < 12 ? i : 12),
          ]),
        ),
    ]);
  }
}

/// Ficha 360° del cliente.
class ClientDetail extends ConsumerStatefulWidget {
  const ClientDetail({super.key, required this.client});
  final Client client;

  @override
  ConsumerState<ClientDetail> createState() => _ClientDetailState();
}

class _ClientDetailState extends ConsumerState<ClientDetail> {
  late final _notes = TextEditingController(text: widget.client.notes);
  late final _prefs = TextEditingController(text: widget.client.preferences);
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    _prefs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final x = widget.client;
    final biz = ref.watch(businessProvider).value;
    final history = ref.watch(clientHistoryProvider(x.id));
    final now = DateTime.now();
    final first = x.name.split(' ').first;
    final due = x.nextSuggestedAt != null && !x.nextSuggestedAt!.isAfter(now);
    final dirty = _notes.text != x.notes || _prefs.text != x.preferences;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      GoldEdgeCard(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Wrap(spacing: 20, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Sparkle(child: InitialsAvatar(x.name, size: 72, ring: true)),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 200, maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(spacing: 8, children: [
                  StatusChip(x.tier, tone: tierTone(x.tier)),
                  if (x.noShows > 0) StatusChip('${x.noShows} inasistencias', tone: Tone.bad),
                  if (x.linkedUid != null) const StatusChip('Reserva online', tone: Tone.info),
                ]),
                const SizedBox(height: 6),
                Text(x.name, style: context.at.d(34, height: 1.1)),
                Text(formatPhoneDigits(x.phone.replaceFirst('+57', '')), style: TextStyle(color: c.muted)),
              ]),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              AureaButton.gold(icon: AI.plus, label: 'Nueva cita', onPressed: () => openNewAppointment(context, ref, client: x)),
              AureaButton(
                icon: AI.chat,
                label: 'WhatsApp',
                onPressed: () => openWhatsApp(x.phone, 'Hola $first, te saludamos de ${biz?.name ?? 'nuestro negocio'}. '),
              ),
              AureaButton(icon: AI.bell, label: 'Recordar en…', onPressed: () => _rebookMenu(context, x, biz)),
            ]),
          ]),
        ),
      ).reveal(0),
      GridCols(cols: Bp.of(context).pick(2, md: 4), children: [
        StatTile(label: 'Visitas', value: x.visitCount, icon: AI.calendar),
        StatTile(label: 'Total gastado', value: x.totalSpent, icon: AI.cash, format: CountFormat.cop),
        _InfoTile(label: 'Última visita', icon: AI.clock, value: x.lastVisitAt == null ? '—' : formatShortDate(x.lastVisitAt!), detail: x.lastServiceName),
        _InfoTile(
          label: 'Volver a sugerir',
          icon: AI.repeat,
          value: x.nextSuggestedAt == null ? '—' : formatShortDate(x.nextSuggestedAt!),
          detail: x.nextSuggestedAt == null
              ? 'Sin visitas cobradas'
              : (x.rebookReminderSent ? 'Ya se le recordó' : (due ? 'Toca recordarle' : relativeTime(x.nextSuggestedAt!, now))),
          highlight: due && !x.rebookReminderSent,
        ),
      ]).reveal(1),
      SplitRow(
        breakAt: 1280,
        left: AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CardTitle(
              eyebrow: 'Historial',
              title: 'Citas',
              trailing: history.hasValue ? StatusChip('${history.value!.length}', dot: false) : null,
            ),
            AsyncValueView<List<Appointment>>(
              value: history,
              loading: const LoadingView(compact: true),
              onRetry: () => ref.invalidate(clientHistoryProvider(x.id)),
              isEmpty: (l) => l.isEmpty,
              empty: const EmptyView(card: false, icon: AI.calendar, title: 'Sin citas', message: 'Su historial aparecerá aquí.'),
              data: (list) => TimelineList(items: [
                for (final a in list.take(15))
                  TimelineEntry(
                    title: '${formatDayTitle(a.start)} · ${a.servicesLabel}',
                    subtitle: '${a.status.label} · ${a.staffName}${a.status == ApptStatus.completada ? ' · ${formatCop(a.paidAmount ?? a.total)}' : ''}',
                    icon: a.status == ApptStatus.completada ? AI.check : (a.status.isOpen ? AI.clock : AI.close),
                    color: c.toneColor(statusTone(a.status)),
                  ),
              ]),
            ),
          ]),
        ).reveal(2),
        right: AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            const CardTitle(eyebrow: 'Ficha', title: 'Notas y preferencias', bottom: 0),
            GlowTextField(label: 'Preferencias', icon: AI.star, controller: _prefs, maxLines: 2, hint: 'Ej: degradado bajo, sin gel', onChanged: (_) => setState(() {})),
            GlowTextField(label: 'Notas internas', icon: AI.edit, controller: _notes, maxLines: 3, onChanged: (_) => setState(() {})),
            AnimatedOpacity(
              opacity: dirty ? 1 : .4,
              duration: Motion.fast,
              child: AureaButton.gold(
                label: 'Guardar ficha',
                icon: AI.check,
                loading: _saving,
                onPressed: !dirty
                    ? null
                    : () async {
                        setState(() => _saving = true);
                        try {
                          await ClientsRepo(requireBiz(ref)).update(x.id, {'notes': _notes.text.trim(), 'preferences': _prefs.text.trim()});
                          showToast('Ficha de $first actualizada.', tone: Tone.ok);
                        } catch (e) {
                          showToast('No se pudo guardar: $e', tone: Tone.bad);
                        } finally {
                          if (mounted) setState(() => _saving = false);
                        }
                      },
              ),
            ),
          ]),
        ).reveal(3),
      ),
    ]);
  }

  void _rebookMenu(BuildContext context, Client x, Business? biz) {
    final options = {...?biz?.rebookOptions, 7, 15, 30}.toList()..sort();
    showAureaModal(
      context,
      eyebrow: x.name,
      title: '¿Cuándo le recordamos volver?',
      maxWidth: 440,
      builder: (context) => ModalBody(
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in options)
            SelectTile(
              label: 'En $d días',
              subtitle: formatShortDate((x.lastVisitAt ?? DateTime.now()).add(Duration(days: d))),
              selected: x.preferredRebookDays == d,
              onTap: () async {
                Navigator.pop(context);
                await ClientsRepo(requireBiz(ref)).setRebook(x, d);
                showToast('Le recordaremos a ${x.name.split(' ').first} volver en $d días.', tone: Tone.ok);
              },
            ),
        ]),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.icon, required this.value, this.detail, this.highlight = false});
  final String label;
  final AI icon;
  final String value;
  final String? detail;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return AureaCard(
      hover: true,
      borderColor: highlight ? c.gold1 : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label.toUpperCase(), style: context.at.label)),
          AIcon(icon, size: 18, color: c.gold),
        ]),
        const SizedBox(height: 8),
        Text(value, style: context.at.d(24.8, color: highlight ? c.gold : null)),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(detail!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: highlight ? c.gold : c.muted)),
        ],
      ]),
    );
  }
}
