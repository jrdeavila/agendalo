import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/booking_link.dart';
import '../../core/format/dates.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/clients_repo.dart';
import '../../data/session.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';
import '../agenda/appointment_forms.dart';
import '../shared_providers.dart';

/// Recordatorios: clientes a los que toca invitar a volver + estado de recordatorios de citas.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final clientsAsync = ref.watch(clientsProvider);
    final due = ref.watch(dueClientsProvider);
    final biz = ref.watch(businessProvider).value;
    final now = DateTime.now();
    final week = ref.watch(upcomingWeekProvider);
    final soonClients = (clientsAsync.value ?? const [])
        .where((x) => x.nextSuggestedAt != null && x.nextSuggestedAt!.isAfter(now) && x.nextSuggestedAt!.difference(now).inDays <= 7)
        .toList()
      ..sort((a, b) => a.nextSuggestedAt!.compareTo(b.nextSuggestedAt!));

    String message(Client x) {
      final first = x.name.split(' ').first;
      final svc = x.lastServiceName == null ? 'tu próxima cita' : 'tu ${x.lastServiceName!.toLowerCase()}';
      final link = biz == null ? '' : ' Reserva aquí: ${bookingLink(biz.slug)}';
      return 'Hola $first 👋 En ${biz?.name ?? 'nuestro negocio'} te extrañamos. Ya es buen momento para $svc.$link';
    }

    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        GridCols(cols: Bp.of(context).pick(1, md: 3), children: [
          StatTile(label: 'Para recordar hoy', value: due.length, icon: AI.bell, valueColor: due.isEmpty ? null : c.gold),
          StatTile(label: 'Les toca esta semana', value: soonClients.length, icon: AI.calendar),
          StatTile(
            label: 'Avisos automáticos',
            value: (clientsAsync.value ?? const []).where((x) => x.rebookChannel == 'push').length,
            icon: AI.send,
            detail: 'Enviados por notificación push',
          ),
        ]).reveal(0),
        SplitRow(
          left: AureaCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CardTitle(
                eyebrow: 'Volver a agendar',
                title: 'Clientes para recordar',
                trailing: due.isEmpty ? null : StatusChip('${due.length}', tone: Tone.gold),
              ),
              Text(
                'Cuando el cliente no tiene la app con notificaciones, escríbele por WhatsApp. Es gratis: se abre el chat con el mensaje listo.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              const SizedBox(height: 16),
              AsyncValueView<List<Client>>(
                value: clientsAsync,
                loading: const LoadingView(compact: true),
                onRetry: () => ref.invalidate(clientsProvider),
                data: (_) => due.isEmpty
                    ? const EmptyView(card: false, icon: AI.check, title: 'Al día', message: 'No hay clientes pendientes por recordar.')
                    : Column(children: [
                        for (final (i, x) in due.indexed)
                          _DueRow(
                            client: x,
                            onWhatsApp: () async {
                              await openWhatsApp(x.phone, message(x));
                              await ClientsRepo(requireBiz(ref)).markReminded(x.id);
                              showToast('${x.name.split(' ').first} quedó marcado como recordado.', tone: Tone.ok);
                            },
                            onBook: () => openNewAppointment(context, ref, client: x),
                            onOpen: () => context.go('/panel/clientes?id=${x.id}'),
                            onSkip: () async {
                              await ClientsRepo(requireBiz(ref)).markReminded(x.id);
                              showToast('Recordatorio descartado.', tone: Tone.info);
                            },
                          ).reveal(i < 10 ? i : 10),
                      ]),
              ),
            ]),
          ).reveal(1),
          right: Column(spacing: 24, children: [
            AureaCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const CardTitle(eyebrow: 'Próximos 7 días', title: 'Les tocará volver'),
                if (soonClients.isEmpty)
                  Text('Nadie en los próximos días.', style: TextStyle(color: c.muted))
                else
                  for (final x in soonClients.take(8))
                    NavItem(
                      leading: InitialsAvatar(x.name, size: 32),
                      icon: null,
                      label: x.name,
                      subtitle: x.lastServiceName ?? '',
                      selected: false,
                      onTap: () => context.go('/panel/clientes?id=${x.id}'),
                      trailing: StatusChip(formatShortDate(x.nextSuggestedAt!), dot: false),
                    ),
              ]),
            ).reveal(2),
            AureaCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const CardTitle(eyebrow: 'Citas', title: 'Recordatorios de citas'),
                Text('Se envían solos por push 24 h y 2 h antes a quien reservó con la app.', style: TextStyle(fontSize: 13, color: c.muted)),
                const SizedBox(height: 12),
                AsyncValueView<List<Appointment>>(
                  value: week,
                  loading: const LoadingView(compact: true),
                  data: (list) {
                    final open = list.where((a) => a.status.isOpen && a.start.isAfter(now)).take(8).toList();
                    if (open.isEmpty) return Text('Sin citas próximas.', style: TextStyle(color: c.muted));
                    return Column(children: [
                      for (final a in open)
                        NavItem(
                          icon: AI.calendar,
                          label: '${a.clientName.split(' ').first} · ${formatDayTitle(a.start)} ${formatHour(a.start)}',
                          selected: false,
                          onTap: () => openAppointmentDrawer(context, ref, a),
                          trailing: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                            StatusChip('24 h', tone: a.reminder24hSent ? Tone.ok : Tone.muted),
                            StatusChip('2 h', tone: a.reminder2hSent ? Tone.ok : Tone.muted),
                          ]),
                        ),
                    ]);
                  },
                ),
              ]),
            ).reveal(3),
          ]),
        ),
      ]),
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.client, required this.onWhatsApp, required this.onBook, required this.onOpen, required this.onSkip});
  final Client client;
  final VoidCallback onWhatsApp;
  final VoidCallback onBook;
  final VoidCallback onOpen;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final x = client;
    final now = DateTime.now();
    final overdue = x.nextSuggestedAt == null ? 0 : now.difference(x.nextSuggestedAt!).inDays;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(ARadius.tile),
        border: Border.all(color: x.rebookChannel == 'whatsapp_pending' ? c.gold1 : c.line),
      ),
      child: Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, children: [
        InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(10),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            InitialsAvatar(x.name, size: 40),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  '${x.lastServiceName ?? 'Última visita'} · ${x.lastVisitAt == null ? '' : formatShortDate(x.lastVisitAt!)}'
                  '${overdue > 0 ? ' · hace $overdue d le tocaba' : ' · le toca hoy'}',
                  style: TextStyle(fontSize: 12, color: overdue > 7 ? c.warn : c.muted),
                ),
              ]),
            ),
          ]),
        ),
        Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          AureaButton.gold(small: true, icon: AI.chat, label: 'WhatsApp', onPressed: onWhatsApp),
          AureaButton(small: true, icon: AI.plus, label: 'Agendar', onPressed: onBook),
          AureaButton.icon(AI.close, small: true, kind: ButtonKind.ghost, tooltip: 'Descartar', onPressed: onSkip),
        ]),
      ]),
    );
  }
}
