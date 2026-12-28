import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/session.dart';
import '../agenda/appointment_forms.dart';
import '../shared_providers.dart';

/// Citas de las próximas 48 h con su estado de aviso y el botón de WhatsApp.
class UpcomingRemindersCard extends ConsumerWidget {
  const UpcomingRemindersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final biz = ref.watch(businessProvider).value;
    final now = DateTime.now();
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        const CardTitle(eyebrow: 'Próximas 48 horas', title: 'Citas por recordar', bottom: 0),
        Text(
          'El aviso push solo llega a citas confirmadas de clientes que lo activaron. A los demás, escríbeles por WhatsApp.',
          style: TextStyle(fontSize: 13, color: c.muted),
        ),
        AsyncValueView<List<Appointment>>(
          value: ref.watch(upcomingWeekProvider),
          loading: const LoadingView(compact: true),
          data: (week) {
            final list = week
                .where((a) => a.status.isOpen && a.start.isAfter(now) && a.start.difference(now).inHours < 48)
                .toList()
              ..sort((a, b) => a.start.compareTo(b.start));
            if (list.isEmpty) return Text('Sin citas en las próximas 48 horas.', style: TextStyle(color: c.muted));
            return Column(spacing: 8, children: [
              for (final a in list)
                Tile(
                  child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, children: [
                    InkWell(
                      onTap: () => openAppointmentDrawer(context, ref, a),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.clientName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${formatDayTitle(a.start)} ${formatHour(a.start)} · ${a.status.label}',
                            style: TextStyle(fontSize: 12, color: c.muted)),
                      ]),
                    ),
                    Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      StatusChip(reminderStatus(a).$1, tone: reminderStatus(a).$2),
                      AureaButton.gold(
                        small: true,
                        icon: AI.chat,
                        label: 'WhatsApp',
                        onPressed: () async {
                          await openWhatsApp(a.clientPhone, appointmentReminderText(a, biz?.name));
                          await AppointmentsRepo(requireBiz(ref)).markWhatsAppReminded(a.id);
                        },
                      ),
                    ]),
                  ]),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
