import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web/web.dart' as web;

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/clients_repo.dart';
import '../../data/repos/summaries_repo.dart';
import '../../domain/metrics.dart';
import '../../shell/app_shell.dart';

/// Reportes: port de views/11-reports.html.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _tab = 'ingresos';
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(summariesProvider);
    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 12, children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedTabs<String>(
              tabs: const [('ingresos', 'Ingresos'), ('servicios', 'Servicios'), ('equipo', 'Equipo'), ('clientes', 'Clientes')],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            SegmentedTabs<int>(tabs: const [(7, '7 d'), (30, '30 d'), (60, '60 d')], value: _days, onChanged: (v) => setState(() => _days = v)),
            AureaButton.icon(AI.printer, tooltip: 'Imprimir', onPressed: () => web.window.print()),
          ]),
        ]).reveal(0),
        AsyncValueView<Map<String, DailySummary>>(
          value: async,
          onRetry: () => ref.invalidate(summariesProvider),
          data: (map) {
            final series = dailySeries(map, DateTime.now(), _days);
            final prev = dailySeries(map, DateTime.now().subtract(Duration(days: _days)), _days);
            return AnimatedSwitcher(
              duration: Motion.long,
              switchInCurve: Motion.gem,
              child: KeyedSubtree(
                key: ValueKey('$_tab$_days'),
                child: switch (_tab) {
                  'servicios' => _ServicesReport(series: series),
                  'equipo' => _TeamReport(series: series),
                  'clientes' => _ClientsReport(days: _days),
                  _ => _IncomeReport(series: series, prev: prev),
                },
              ),
            );
          },
        ),
      ]),
    );
  }
}

int _sum(List<DailySummary> s, int Function(DailySummary) f) => s.fold<int>(0, (t, d) => t + f(d));

class _IncomeReport extends StatelessWidget {
  const _IncomeReport({required this.series, required this.prev});
  final List<DailySummary> series;
  final List<DailySummary> prev;

  @override
  Widget build(BuildContext context) {
    final income = _sum(series, (d) => d.income);
    final appts = _sum(series, (d) => d.appointments);
    final extras = _sum(series, (d) => d.extras);
    final best = series.isEmpty ? null : series.reduce((a, b) => a.income >= b.income ? a : b);
    final weeks = weeklyTotals(series);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      GridCols(cols: Bp.of(context).pick(2, lg: 4), children: [
        StatTile(label: 'Ingresos', value: income, icon: AI.cash, format: CountFormat.cop, detail: deltaLabel(pctChange(income, _sum(prev, (d) => d.income)), 'vs. periodo anterior')),
        StatTile(label: 'Citas atendidas', value: appts, icon: AI.check, detail: deltaLabel(pctChange(appts, _sum(prev, (d) => d.appointments)), 'vs. anterior')),
        StatTile(label: 'Ticket promedio', value: appts == 0 ? 0 : income ~/ appts, icon: AI.tag, format: CountFormat.cop),
        StatTile(
          label: 'Mejor día',
          value: best?.income ?? 0,
          icon: AI.star,
          format: CountFormat.cop,
          detail: best == null || best.income == 0 ? null : formatDayTitle(parseDayKey(best.date)),
        ),
      ]).reveal(1),
      AureaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardTitle(eyebrow: 'Diario', title: 'Ingresos por día', trailing: Text(formatCop(income), style: context.at.d(24))),
          LineChart(
            values: series.map((d) => d.income).toList(),
            labels: series.map((d) => formatShortDate(parseDayKey(d.date))).toList(),
            height: 260,
          ),
        ]),
      ).reveal(2),
      SplitRow(
        breakAt: 900,
        leftFlex: 1,
        left: AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const CardTitle(eyebrow: 'Semanal', title: 'Ingresos por semana'),
            BarChart(items: [for (final (l, v) in weeks) BarItem(l, v)], money: true, mono: true),
          ]),
        ).reveal(3),
        right: AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const CardTitle(eyebrow: 'Composición', title: 'Servicios vs. extras'),
            Center(
              child: DonutChart(
                items: [BarItem('Servicios', income - extras, color: context.au.gold1), BarItem('Extras', extras, color: context.au.rose)],
                center: income == 0 ? '0 %' : '${(extras / income * 100).round()} %',
                sub: 'en extras',
              ),
            ),
            const SizedBox(height: 16),
            ChartLegend(items: [BarItem('Servicios', income - extras, color: context.au.gold1), BarItem('Extras', extras, color: context.au.rose)]),
          ]),
        ).reveal(4),
      ),
    ]);
  }
}

class _ServicesReport extends ConsumerWidget {
  const _ServicesReport({required this.series});
  final List<DailySummary> series;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final services = ref.watch(servicesProvider).value ?? const [];
    final by = sumMaps(series.map((d) => d.byService));
    final total = by.values.fold<num>(0, (t, v) => t + v);
    final ranked = by.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    String name(String id) => services.where((s) => s.id == id).firstOrNull?.name ?? id;
    final pal = c.pal;
    final items = [for (final (i, e) in ranked.take(6).indexed) BarItem(name(e.key), e.value, color: pal[i % pal.length])];
    if (ranked.isEmpty) return const EmptyView(icon: AI.scissors, title: 'Sin datos', message: 'No hay cobros en el periodo.');
    return SplitRow(
      leftFlex: 1,
      breakAt: 1024,
      left: AureaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const CardTitle(eyebrow: 'Participación', title: 'Ingresos por servicio'),
          Center(child: DonutChart(items: items, center: shortNumber(total), sub: 'COP', size: 220)),
          const SizedBox(height: 16),
          ChartLegend(items: items),
        ]),
      ).reveal(1),
      right: AureaCard(
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 8), child: CardTitle(eyebrow: 'Ranking', title: 'Los que más facturan')),
          DenseTable(
            columns: const [DenseColumn.fixed('#', 44), DenseColumn('Servicio', flex: 3), DenseColumn('Ingresos', numeric: true), DenseColumn('Participación', flex: 2)],
            rows: [
              for (final (i, e) in ranked.indexed)
                [
                  Text('${i + 1}', style: context.at.d(18, color: c.gold)),
                  Text(name(e.key), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(formatCop(e.value.toInt()), style: const TextStyle(fontFeatures: AureaText.tabular)),
                  Row(spacing: 8, children: [
                    Expanded(child: ProgressBar(value: total == 0 ? 0 : e.value / total, height: 6)),
                    SizedBox(width: 40, child: Text('${total == 0 ? 0 : (e.value / total * 100).round()} %', style: TextStyle(fontSize: 12, color: c.muted))),
                  ]),
                ],
            ],
          ),
        ]),
      ).reveal(2),
    );
  }
}

class _TeamReport extends ConsumerWidget {
  const _TeamReport({required this.series});
  final List<DailySummary> series;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final staff = ref.watch(staffProvider).value ?? const [];
    final by = sumMaps(series.map((d) => d.byStaff));
    final total = by.values.fold<num>(0, (t, v) => t + v);
    final ns = noShowRate(series);
    String name(String id) => staff.where((s) => s.id == id).firstOrNull?.name ?? id;
    final ranked = by.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      GridCols(cols: Bp.of(context).pick(1, md: 3), children: [
        StatTile(label: 'Producción del equipo', value: total, icon: AI.users, format: CountFormat.cop),
        StatTile(label: 'Inasistencias', value: _sum(series, (d) => d.noShows), icon: AI.ban),
        StatTile(label: 'Tasa de inasistencia', value: ns, icon: AI.alert, format: CountFormat.pct, valueColor: ns > 10 ? c.bad : c.ok, detail: 'Meta: menos de 10 %'),
      ]).reveal(1),
      AureaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const CardTitle(eyebrow: 'Producción', title: 'Ingresos por profesional'),
          if (ranked.isEmpty)
            Text('Sin datos en el periodo.', style: TextStyle(color: c.muted))
          else
            BarChart(items: [for (final e in ranked) BarItem(name(e.key).split(' ').first, e.value)], money: true, height: 240),
        ]),
      ).reveal(2),
    ]);
  }
}

class _ClientsReport extends ConsumerWidget {
  const _ClientsReport({required this.days});
  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final clients = ref.watch(clientsProvider).value ?? const [];
    final from = DateTime.now().subtract(Duration(days: days));
    final nuevos = clients.where((x) => x.createdAt != null && x.createdAt!.isAfter(from)).length;
    final activos = clients.where((x) => x.lastVisitAt != null && x.lastVisitAt!.isAfter(from)).toList();
    final recurrentes = activos.where((x) => x.visitCount >= 2).length;
    final perdidos = clients.where((x) => x.nextSuggestedAt != null && x.nextSuggestedAt!.isBefore(DateTime.now().subtract(const Duration(days: 30)))).length;
    final tiers = {'VIP': 0, 'Frecuente': 0, 'Nuevo': 0};
    for (final x in clients) {
      tiers.update(x.tier, (v) => v + 1);
    }
    final top = [...clients]..sort((a, b) => b.totalSpent.compareTo(a.totalSpent));
    final tierItems = [
      BarItem('VIP', tiers['VIP']!, color: c.gold1),
      BarItem('Frecuentes', tiers['Frecuente']!, color: c.ok),
      BarItem('Nuevos', tiers['Nuevo']!, color: c.info),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
      GridCols(cols: Bp.of(context).pick(2, lg: 4), children: [
        StatTile(label: 'Clientes nuevos', value: nuevos, icon: AI.userplus),
        StatTile(label: 'Atendidos', value: activos.length, icon: AI.users),
        StatTile(label: 'Recurrentes', value: recurrentes, icon: AI.repeat, detail: activos.isEmpty ? null : '${(recurrentes / activos.length * 100).round()} % de los atendidos'),
        StatTile(label: 'En riesgo', value: perdidos, icon: AI.alert, detail: 'Más de 30 días sin volver', valueColor: perdidos > 0 ? c.warn : null),
      ]).reveal(1),
      SplitRow(
        leftFlex: 1,
        left: AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const CardTitle(eyebrow: 'Fidelidad', title: 'Clientes por frecuencia'),
            Center(child: DonutChart(items: tierItems, center: '${clients.length}', sub: 'clientes')),
            const SizedBox(height: 16),
            ChartLegend(items: tierItems, money: false),
          ]),
        ).reveal(2),
        right: AureaCard(
          padding: EdgeInsets.zero,
          clip: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 8), child: CardTitle(eyebrow: 'Top 10', title: 'Mejores clientes')),
            DenseTable(
              columns: const [DenseColumn('Cliente', flex: 3), DenseColumn('Visitas', numeric: true), DenseColumn('Total', numeric: true)],
              rows: [
                for (final x in top.take(10))
                  [
                    Row(spacing: 8, children: [InitialsAvatar(x.name, size: 28), Expanded(child: Text(x.name, overflow: TextOverflow.ellipsis))]),
                    Text('${x.visitCount}'),
                    Text(formatCop(x.totalSpent), style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: AureaText.tabular)),
                  ],
              ],
            ),
          ]),
        ).reveal(3),
      ),
    ]);
  }
}
