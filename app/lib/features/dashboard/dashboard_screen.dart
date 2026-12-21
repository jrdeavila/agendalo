import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/summaries_repo.dart';
import '../../data/session.dart';
import '../../domain/metrics.dart';
import '../../shell/app_shell.dart';
import '../agenda/appointment_forms.dart';
import '../shared_providers.dart';

/// Tablero: port de views/01-dashboard.html en contexto de barbería/spa.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(summariesProvider);
    final today = ref.watch(todayAppointmentsProvider);
    return PageFrame(
      child: switch ((summaries, today)) {
        (AsyncError(:final error), _) || (_, AsyncError(:final error)) => ErrorView(
            error: error,
            onRetry: () {
              ref.invalidate(summariesProvider);
              ref.invalidate(appointmentsInRangeProvider);
            },
          ),
        (AsyncData(), AsyncData()) => const _DashboardBody(),
        _ => const LoadingView(),
      },
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bp = Bp.of(context);
    final owner = ref.watch(membershipProvider).value?.isOwner ?? false;
    final gap = 24.0;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [
      // Fila 1: héroe + caja de hoy
      SplitRow(
        breakAt: 1280,
        left: const _Hero().reveal(0),
        right: owner ? const _CashCard().reveal(1) : const _MyDayCard().reveal(1),
      ),
      // Fila 2: KPIs
      _Kpis(owner: owner).reveal(2),
      // Fila 3: ingresos 30 días + alertas
      SplitRow(
        left: owner ? const _IncomeCard().reveal(3) : const _UpcomingCard().reveal(3),
        right: const _AlertsCard().reveal(4),
      ),
      // Fila 4: servicios top + próximas + últimos cobros
      if (bp.xl)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: gap, children: [
          const Expanded(child: _TopServicesCard()),
          if (owner) const Expanded(child: _UpcomingCard()),
          const Expanded(child: _LastPaymentsCard()),
        ]).reveal(5)
      else ...[
        const _TopServicesCard().reveal(5),
        if (owner) const _UpcomingCard().reveal(6),
        const _LastPaymentsCard().reveal(7),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ HÉROE

class _Hero extends ConsumerWidget {
  const _Hero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final now = DateTime.now();
    final user = ref.watch(authStateProvider).value;
    final member = ref.watch(membershipProvider).value;
    final profile = ref.watch(userProfileProvider).value;
    final full = member?.name.isNotEmpty == true
        ? member!.name
        : ((profile?['name'] as String?) ?? user?.displayName ?? user?.email?.split('@').first ?? '');
    final first = full.split(' ').first;
    final appts = (ref.watch(todayAppointmentsProvider).value ?? const []).where((a) => a.status != ApptStatus.cancelada).toList();
    final pending = appts.where((a) => a.status == ApptStatus.pendiente).length;
    final due = ref.watch(dueClientsProvider).length;
    final wide = Bp.of(context).md;

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Eyebrow(formatLongDate(now)),
      const SizedBox(height: 8),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${greetingFor(now)}, '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GoldText('$first.', shimmer: true, style: context.at.d(wide ? 44 : 34, weight: FontWeight.w600)),
          ),
        ]),
        style: context.at.d(wide ? 44 : 34, height: 1.1),
      ),
      const SizedBox(height: 10),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text.rich(
          TextSpan(style: TextStyle(color: c.ink2, fontSize: 15, height: 1.5), children: [
            const TextSpan(text: 'Hoy tienes '),
            TextSpan(text: '${appts.length} ${appts.length == 1 ? 'cita' : 'citas'}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
            if (pending > 0) ...[
              const TextSpan(text: ', '),
              TextSpan(text: '$pending por confirmar', style: TextStyle(color: c.warn, fontWeight: FontWeight.w600)),
            ],
            const TextSpan(text: ' y '),
            TextSpan(text: '$due ${due == 1 ? 'cliente' : 'clientes'}', style: TextStyle(color: c.gold, fontWeight: FontWeight.w600)),
            const TextSpan(text: ' para recordarles volver.'),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Wrap(spacing: 8, runSpacing: 8, children: [
        AureaButton.gold(icon: AI.plus, label: 'Nueva cita', onPressed: () => openNewAppointment(context, ref)),
        AureaButton(icon: AI.calendar, label: 'Ver agenda', onPressed: () => context.go('/panel/agenda')),
        if (due > 0) AureaButton(icon: AI.bell, label: 'Recordatorios', badge: due, onPressed: () => context.go('/panel/recordatorios')),
      ]),
    ]);

    return GoldEdgeCard(
      child: Padding(
        padding: EdgeInsets.all(wide ? 32 : 22),
        child: wide
            ? Row(spacing: 24, children: [
                Expanded(child: text),
                SizedBox(
                  width: 200,
                  height: 200,
                  child: Sparkle(child: TintedPhoto('assets/img/hero-tools.jpg', radius: 100, semanticLabel: 'Herramientas de barbería')),
                ),
              ])
            : text,
      ),
    );
  }
}

// ------------------------------------------------------------------ CAJA DE HOY

class _CashCard extends ConsumerWidget {
  const _CashCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final map = ref.watch(summariesProvider).value ?? const {};
    final series = dailySeries(map, DateTime.now(), 14);
    final today = series.last;
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          eyebrow: 'Caja de hoy',
          title: 'Ingresos cobrados',
          trailing: const LiveDot(),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: CountUp(today.income, format: CountFormat.cop, style: context.at.d(42, height: 1))),
          Sparkline(values: series.map((d) => d.income).toList(), width: 110, height: 40),
        ]),
        const SizedBox(height: 6),
        Text('${today.appointments} ${today.appointments == 1 ? 'cita atendida' : 'citas atendidas'}'
            '${today.extras > 0 ? ' · ${formatCop(today.extras)} en extras' : ''}',
            style: TextStyle(color: c.muted, fontSize: 13)),
        const SizedBox(height: 16),
        Row(spacing: 8, children: [
          for (final m in ['efectivo', 'nequi', 'daviplata'])
            Expanded(
              child: Tile(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(paymentMethods[m]!.toUpperCase(), style: context.at.label),
                  const SizedBox(height: 4),
                  CountUp(today.byMethod[m] ?? 0, format: CountFormat.cop, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: AureaButton(small: true, kind: ButtonKind.ghost, label: 'Abrir caja', trailingIcon: AI.chev, onPressed: () => context.go('/panel/caja')),
        ),
      ]),
    );
  }
}

/// Para el equipo (sin acceso a caja): su propio día.
class _MyDayCard extends ConsumerWidget {
  const _MyDayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final staffId = ref.watch(membershipProvider).value?.staffId;
    final mine = (ref.watch(todayAppointmentsProvider).value ?? const [])
        .where((a) => a.staffId == staffId && a.status != ApptStatus.cancelada)
        .toList();
    final done = mine.where((a) => a.status == ApptStatus.completada).length;
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CardTitle(eyebrow: 'Mi día', title: 'Tus citas de hoy', trailing: LiveDot()),
        CountUp(mine.length, style: context.at.d(48, height: 1)),
        const SizedBox(height: 8),
        Text('$done atendidas · ${mine.length - done} por atender', style: TextStyle(color: c.muted)),
        const SizedBox(height: 12),
        ProgressBar(value: mine.isEmpty ? 0 : done / mine.length),
      ]),
    );
  }
}

// ------------------------------------------------------------------ KPIs

class _Kpis extends ConsumerWidget {
  const _Kpis({required this.owner});
  final bool owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final now = DateTime.now();
    final map = ref.watch(summariesProvider).value ?? const {};
    final s60 = dailySeries(map, now, 70);
    final last31 = s60.sublist(s60.length - 31);
    final today = last31.last;
    final prev30 = last31.sublist(0, 30).where((d) => d.income > 0).toList();
    final avg = prev30.isEmpty ? 0 : prev30.fold<int>(0, (t, d) => t + d.income) / prev30.length;

    final b = toBogota(now);
    final monthKey = '${b.year}-${b.month.toString().padLeft(2, '0')}';
    final pm = DateTime(b.year, b.month - 1);
    final prevKey = '${pm.year}-${pm.month.toString().padLeft(2, '0')}';
    int sumWhere(bool Function(String) f) =>
        s60.where((d) => f(d.date)).fold<int>(0, (t, d) => t + d.income);
    final month = sumWhere((k) => k.startsWith(monthKey));
    // mes anterior hasta el mismo día, para comparar justo
    final prevMonth = sumWhere((k) => k.startsWith(prevKey) && int.parse(k.substring(8)) <= b.day);

    final appts = (ref.watch(todayAppointmentsProvider).value ?? const []).where((a) => a.status != ApptStatus.cancelada).toList();
    final occ = ref.watch(todayOccupancyProvider);
    final due = ref.watch(dueClientsProvider).length;
    final ns = noShowRate(last31.sublist(0, 30));

    final dToday = pctChange(today.income, avg);
    final dMonth = pctChange(month, prevMonth);

    final tiles = [
      if (owner) ...[
        StatTile(label: 'Hoy', value: today.income, icon: AI.cash, format: CountFormat.cop, detail: deltaLabel(dToday, 'vs. promedio')),
        StatTile(label: 'Este mes', value: month, icon: AI.chart, format: CountFormat.cop, detail: deltaLabel(dMonth, 'vs. mes anterior')),
      ],
      StatTile(
        label: 'Citas de hoy',
        value: appts.length,
        icon: AI.calendar,
        detail: '${appts.where((a) => a.status == ApptStatus.completada).length} atendidas',
      ),
      StatTile(label: 'Ocupación', value: occ * 100, icon: AI.clock, format: CountFormat.pct, detail: 'Horas reservadas del equipo'),
      StatTile(label: 'Por recordar', value: due, icon: AI.bell, detail: 'Clientes que ya deberían volver', valueColor: due > 0 ? c.gold : null),
      StatTile(
        label: 'Inasistencia',
        value: ns,
        icon: AI.ban,
        format: CountFormat.pct,
        detail: '30 días · meta < 10 %',
        valueColor: ns > 10 ? c.bad : c.ok,
      ),
    ];
    final cols = Bp.of(context).pick(2, md: 3, xl: tiles.length);
    return GridCols(cols: cols, children: tiles);
  }
}

// ------------------------------------------------------------------ INGRESOS 30 DÍAS

class _IncomeCard extends ConsumerWidget {
  const _IncomeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final map = ref.watch(summariesProvider).value ?? const {};
    final series = dailySeries(map, DateTime.now(), 30);
    final total = series.fold<int>(0, (t, d) => t + d.income);
    final worked = series.where((d) => d.income > 0).length;
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          eyebrow: 'Últimos 30 días',
          title: 'Ingresos diarios',
          trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatCop(total), style: context.at.d(24)),
            Text('Promedio ${formatCop(worked == 0 ? 0 : total ~/ worked)} por día trabajado', style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        ),
        LineChart(
          values: series.map((d) => d.income).toList(),
          labels: series.map((d) => formatShortDate(parseDayKey(d.date))).toList(),
          height: 240,
          semanticLabel: 'Ingresos diarios de los últimos 30 días, total ${formatCop(total)}',
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ ALERTAS

class _AlertsCard extends ConsumerWidget {
  const _AlertsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final now = DateTime.now();
    final week = ref.watch(upcomingWeekProvider).value ?? const [];
    final todayList = ref.watch(todayAppointmentsProvider).value ?? const [];
    final pending = week.where((a) => a.status == ApptStatus.pendiente).toList();
    final due = ref.watch(dueClientsProvider);
    final late = todayList.where((a) => a.status == ApptStatus.confirmada && a.end.isBefore(now)).toList();
    final soon = week.where((a) => a.status.isOpen && !a.reminder24hSent && a.start.difference(now).inHours < 24 && a.start.isAfter(now)).toList();

    final alerts = <(Tone, AI, String, String, VoidCallback)>[
      if (pending.isNotEmpty)
        (Tone.warn, AI.calendar, '${pending.length} ${pending.length == 1 ? 'reserva online' : 'reservas online'} por confirmar',
            pending.take(2).map((a) => '${a.clientName.split(' ').first} ${formatDayTitle(a.start).toLowerCase()}').join(' · '),
            () => openAppointmentDrawer(context, ref, pending.first)),
      if (late.isNotEmpty)
        (Tone.bad, AI.clock, '${late.length} ${late.length == 1 ? 'cita pasó' : 'citas pasaron'} sin cobrar',
            'Márcalas como atendidas o como inasistencia', () => openAppointmentDrawer(context, ref, late.first)),
      if (due.isNotEmpty)
        (Tone.gold, AI.bell, '${due.length} ${due.length == 1 ? 'cliente' : 'clientes'} para recordar',
            due.take(3).map((x) => x.name.split(' ').first).join(', '), () => context.go('/panel/recordatorios')),
      if (soon.isNotEmpty)
        (Tone.info, AI.chat, '${soon.length} ${soon.length == 1 ? 'cita' : 'citas'} en menos de 24 h sin recordatorio',
            'Envía el recordatorio por WhatsApp', () => openAppointmentDrawer(context, ref, soon.first)),
    ];

    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(eyebrow: 'Atención', title: 'Alertas', trailing: alerts.isEmpty ? null : StatusChip('${alerts.length}', tone: Tone.warn)),
        if (alerts.isEmpty)
          const EmptyView(card: false, icon: AI.check, title: 'Todo en orden', message: 'No hay reservas por confirmar ni clientes pendientes.')
        else
          for (final (i, (tone, icon, title, sub, onTap)) in alerts.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AureaCard(
                padding: const EdgeInsets.all(12),
                onTap: onTap,
                color: Color.alphaBlend(c.toneBg(tone), c.surface),
                borderColor: Colors.transparent,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                  AIcon(icon, color: c.toneColor(tone)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12.5, color: c.ink2)),
                    ]),
                  ),
                  AIcon(AI.chev, size: 16, color: c.muted),
                ]),
              ).reveal(i),
            ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ SERVICIOS TOP

class _TopServicesCard extends ConsumerWidget {
  const _TopServicesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final services = ref.watch(servicesProvider).value ?? const [];
    final map = ref.watch(summariesProvider).value ?? const {};
    final by = sumMaps(dailySeries(map, DateTime.now(), 30).map((d) => d.byService));
    final ranked = services.where((s) => by.containsKey(s.id)).toList()..sort((a, b) => (by[b.id] ?? 0).compareTo(by[a.id] ?? 0));
    final top = (ranked.isEmpty ? services : ranked).take(4).toList();
    final max = top.isEmpty ? 1 : top.map((s) => by[s.id] ?? 0).fold<num>(1, (m, v) => v > m ? v : m);

    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          eyebrow: '30 días',
          title: 'Servicios más pedidos',
          trailing: AureaButton(small: true, kind: ButtonKind.ghost, label: 'Ver todos', onPressed: () => context.go('/panel/servicios')),
        ),
        if (top.isEmpty)
          const EmptyView(card: false, icon: AI.scissors, title: 'Sin servicios', message: 'Crea tu catálogo en Servicios.')
        else
          for (final s in top)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(spacing: 12, children: [
                SizedBox(width: 52, height: 52, child: TintedPhoto(s.photo ?? '', radius: 12, semanticLabel: s.name)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                    Row(children: [
                      Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                      Text(formatCop((by[s.id] ?? 0).toInt()), style: TextStyle(fontSize: 13, color: c.ink2, fontFeatures: AureaText.tabular)),
                    ]),
                    ProgressBar(value: (by[s.id] ?? 0) / max, height: 6),
                    Text('${formatCop(s.price)} · ${formatDuration(s.duration)}', style: TextStyle(fontSize: 12, color: c.muted)),
                  ]),
                ),
              ]),
            ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ PRÓXIMAS CITAS

class _UpcomingCard extends ConsumerWidget {
  const _UpcomingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final member = ref.watch(membershipProvider).value;
    final mineOnly = member != null && !member.isOwner;
    final list = (ref.watch(upcomingWeekProvider).value ?? const [])
        .where((a) => a.status.isOpen && a.end.isAfter(now) && (!mineOnly || a.staffId == member.staffId))
        .take(6)
        .toList();
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          eyebrow: 'En camino',
          title: 'Próximas citas',
          trailing: AureaButton(small: true, kind: ButtonKind.ghost, label: 'Agenda', onPressed: () => context.go('/panel/agenda')),
        ),
        if (list.isEmpty)
          EmptyView(
            card: false,
            icon: AI.calendar,
            title: 'Sin citas próximas',
            message: 'Comparte tu link de reservas o agenda una cita.',
            actionLabel: 'Nueva cita',
            onAction: () => openNewAppointment(context, ref),
          )
        else
          for (final a in list)
            NavItem(
              leading: InitialsAvatar(a.clientName, size: 36),
              icon: null,
              label: a.clientName,
              subtitle: '${formatDayTitle(a.start)} · ${formatHour(a.start)} · ${a.servicesLabel}',
              selected: false,
              onTap: () => openAppointmentDrawer(context, ref, a),
              trailing: a.start.isBefore(now)
                  ? const StatusChip('En curso', tone: Tone.ok)
                  : StatusChip(relativeTime(a.start, now), tone: a.start.difference(now).inMinutes < 60 ? Tone.gold : Tone.muted),
            ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ ÚLTIMOS COBROS

class _LastPaymentsCard extends ConsumerWidget {
  const _LastPaymentsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final member = ref.watch(membershipProvider).value;
    final mineOnly = member != null && !member.isOwner;
    final list = (ref.watch(lastWeekProvider).value ?? const [])
        .where((a) => a.status == ApptStatus.completada && (!mineOnly || a.staffId == member.staffId))
        .toList()
      ..sort((a, b) => (b.completedAt ?? b.start).compareTo(a.completedAt ?? a.start));
    return AureaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          eyebrow: 'Libro de caja',
          title: 'Últimos cobros',
          trailing: mineOnly ? null : AureaButton(small: true, kind: ButtonKind.ghost, label: 'Caja', onPressed: () => context.go('/panel/caja')),
        ),
        if (list.isEmpty)
          const EmptyView(card: false, icon: AI.cash, title: 'Sin cobros esta semana', message: 'Al completar una cita aparecerá aquí.')
        else
          TimelineList(items: [
            for (final a in list.take(6))
              TimelineEntry(
                title: '${a.clientName} · ${formatCop(a.paidAmount ?? a.total)}',
                subtitle: '${formatDayTitle(a.start)} · ${a.servicesLabel} · ${paymentMethods[a.paymentMethod] ?? 'Pago'}',
                icon: a.paymentMethod == 'efectivo' ? AI.cash : AI.card,
                color: c.gold1,
              ),
          ]),
      ]),
    );
  }
}
