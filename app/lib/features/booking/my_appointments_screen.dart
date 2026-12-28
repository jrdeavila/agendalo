import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../agenda/appointment_forms.dart' show statusTone;
import '../auth/auth_providers.dart';
import 'app_cards.dart';
import 'booking_repo.dart';
import 'public_page.dart';
import 'visitor.dart';

/// /n/:slug/mis-citas: las citas de este cliente en este negocio.
class MyAppointmentsScreen extends ConsumerWidget {
  const MyAppointmentsScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final muted = TextStyle(color: c.muted, fontSize: 16);
    final business = ref.watch(bookingBusinessProvider(slug));
    final biz = business.value;
    if (biz == null) {
      return PublicPage(children: [
        business.isLoading
            ? const LoadingView()
            : const EmptyView(icon: AI.store, title: 'No encontramos este negocio', message: 'Revisa que el link esté completo.'),
      ]);
    }
    final visitor = ref.watch(visitorProvider).value;
    final google = GoogleButton(onContinue: continueWithGoogle, errorMessage: authErrorMessage);

    Widget list() => AsyncValueView<List<Appointment>>(
          value: ref.watch(myAppointmentsProvider((biz.id, visitor!.uid))),
          loading: const LoadingView(compact: true),
          onRetry: () => ref.invalidate(myAppointmentsProvider((biz.id, visitor.uid))),
          data: (all) => all.isEmpty
              ? Text('No tienes citas aquí todavía.', style: muted)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  for (final a in all)
                    AureaCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
                        Text('${formatDayTitle(a.start)}, ${formatHour(a.start)}', style: context.at.d(24, height: 1.1)),
                        Text('${a.servicesLabel} · con ${a.staffName}', style: muted),
                        Text(formatCop(a.total), style: muted),
                        StatusChip(a.status.label, tone: statusTone(a.status)),
                      ]),
                    ),
                ]),
        );

    return Title(
      title: 'Mis citas · ${biz.name}',
      color: c.gold,
      child: PublicPage(children: [
        BusinessHeader(biz, eyebrow: 'Mis citas'),
        if (visitor == null) ...[
          Text('Entra con Google para ver las citas que reservaste con tu cuenta.', style: muted),
          google,
        ] else ...[
          list(),
          if (!visitor.google) ...[
            Text('Entra con Google para verlas también en otro celular.', style: muted),
            google,
          ],
          BusinessAppCard(business: biz),
        ],
        AureaButton.gold(label: 'Reservar cita', expand: true, onPressed: () => context.go('/n/$slug/reservar')),
      ]),
    );
  }
}
