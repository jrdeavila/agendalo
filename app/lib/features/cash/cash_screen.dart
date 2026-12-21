import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web/web.dart' as web;

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/summaries_repo.dart';
import '../../domain/metrics.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';
import '../agenda/appointment_forms.dart';

class CashScreen extends ConsumerStatefulWidget {
  const CashScreen({super.key});

  @override
  ConsumerState<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends ConsumerState<CashScreen> {
  int _days = 1;
  String? _method;
  String? _staff;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final now = DateTime.now();
    final range = dayRangeOf(now.subtract(Duration(days: _days - 1)), days: _days);
    final apptsAsync = ref.watch(appointmentsInRangeProvider(range));
    final staff = ref.watch(staffProvider).value ?? const [];
    final summaries = ref.watch(summariesProvider).value ?? const {};

    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 12,
          spacing: 12,
          children: [
            SegmentedTabs<int>(
              tabs: const [(1, 'Hoy'), (7, '7 días'), (30, '30 días')],
              value: _days,
              onChanged: (d) => setState(() => _days = d),
            ),
            Wrap(spacing: 8, children: [
              AureaButton(icon: AI.printer, label: 'Imprimir', onPressed: () => web.window.print()),
              AureaButton.gold(icon: AI.check, label: 'Cierre del día', onPressed: () => _openClosing(context, summaries)),
            ]),
          ],
        ).reveal(0),
        AsyncValueView<List<Appointment>>(
          value: apptsAsync,
          onRetry: () => ref.invalidate(appointmentsInRangeProvider(range)),
          data: (appts) {
            final paid = appts.where((a) => a.status == ApptStatus.completada).toList()
              ..sort((a, b) => (b.completedAt ?? b.start).compareTo(a.completedAt ?? a.start));
            final filtered = paid.where((a) => (_method == null || a.paymentMethod == _method) && (_staff == null || a.staffId == _staff)).toList();
            int amount(Appointment a) => a.paidAmount ?? a.total;
            final income = filtered.fold<int>(0, (t, a) => t + amount(a));
            final extras = filtered.fold<int>(
                0, (t, a) => t + a.addons.fold<int>(0, (s, x) => s + x.price) + a.customExtras.fold<int>(0, (s, x) => s + x.price));
            final noShows = appts.where((a) => a.status == ApptStatus.noAsistio).length;
            final byMethod = <String, int>{};
            final byStaff = <String, int>{};
            for (final a in filtered) {
              byMethod.update(a.paymentMethod ?? 'efectivo', (v) => v + amount(a), ifAbsent: () => amount(a));
              byStaff.update(a.staffName, (v) => v + amount(a), ifAbsent: () => amount(a));
            }
            // comparación con el periodo anterior (dailySummaries)
            final prev = dailySeries(summaries, now.subtract(Duration(days: _days)), _days).fold<int>(0, (t, d) => t + d.income);
            final delta = pctChange(paid.fold<int>(0, (t, a) => t + amount(a)), prev);
            final pal = c.pal;

            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
              GridCols(cols: Bp.of(context).pick(2, lg: 4), children: [
                StatTile(label: 'Ingresos', value: income, icon: AI.cash, format: CountFormat.cop, detail: deltaLabel(delta, 'vs. periodo anterior')),
                StatTile(label: 'Cobros', value: filtered.length, icon: AI.check, detail: '$noShows inasistencias'),
                StatTile(
                  label: 'Ticket promedio',
                  value: filtered.isEmpty ? 0 : income ~/ filtered.length,
                  icon: AI.tag,
                  format: CountFormat.cop,
                ),
                StatTile(label: 'En extras', value: extras, icon: AI.plus, format: CountFormat.cop, detail: income == 0 ? null : '${(extras / income * 100).round()} % del total'),
              ]).reveal(1),
              SplitRow(
                left: AureaCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: CardTitle(
                        eyebrow: 'Libro de caja',
                        title: 'Cobros registrados',
                        trailing: StatusChip('${filtered.length}', dot: false),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                        SelectTile(dense: true, label: 'Todos', selected: _method == null, onTap: () => setState(() => _method = null)),
                        for (final m in paymentMethods.entries)
                          SelectTile(dense: true, label: m.value, selected: _method == m.key, onTap: () => setState(() => _method = m.key)),
                        const SizedBox(width: 12),
                        for (final s in staff)
                          SelectTile(
                            dense: true,
                            icon: AI.user,
                            label: s.firstName,
                            selected: _staff == s.id,
                            onTap: () => setState(() => _staff = _staff == s.id ? null : s.id),
                          ),
                      ]),
                    ),
                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: EmptyView(card: false, icon: AI.cash, title: 'Sin cobros', message: 'No hay cobros con esos filtros en el periodo.'),
                      )
                    else
                      DenseTable(
                        columns: const [
                          DenseColumn.fixed('Hora', 86),
                          DenseColumn('Cliente', flex: 2),
                          DenseColumn('Servicios', flex: 3, minWidth: 160),
                          DenseColumn('Profesional'),
                          DenseColumn('Método'),
                          DenseColumn('Valor', numeric: true),
                        ],
                        rows: [
                          for (final a in filtered)
                            [
                              Text(_days == 1 ? formatHour(a.start) : formatShortDate(a.start), style: const TextStyle(fontFeatures: AureaText.tabular)),
                              Text(a.clientName, overflow: TextOverflow.ellipsis),
                              Text(
                                '${a.servicesLabel}${a.addons.isNotEmpty || a.customExtras.isNotEmpty ? ' + extras' : ''}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: c.ink2),
                              ),
                              Text(a.staffName.split(' ').first),
                              Align(alignment: Alignment.centerLeft, child: StatusChip(paymentMethods[a.paymentMethod] ?? '—', tone: a.paymentMethod == 'efectivo' ? Tone.ok : Tone.info)),
                              Text(formatCop(amount(a)), style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: AureaText.tabular)),
                            ],
                        ],
                        onRowTap: (i) => openAppointmentDrawer(context, ref, filtered[i]),
                      ),
                  ]),
                ).reveal(2),
                right: Column(spacing: 24, children: [
                  AureaCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const CardTitle(eyebrow: 'Distribución', title: 'Por método de pago'),
                      if (byMethod.isEmpty)
                        Text('Sin datos', style: TextStyle(color: c.muted))
                      else ...[
                        Center(
                          child: DonutChart(
                            items: [
                              for (final (i, e) in byMethod.entries.indexed) BarItem(paymentMethods[e.key] ?? e.key, e.value, color: pal[i % pal.length]),
                            ],
                            center: shortNumber(income),
                            sub: 'COP',
                          ),
                        ),
                        const SizedBox(height: 16),
                        ChartLegend(items: [
                          for (final (i, e) in byMethod.entries.indexed) BarItem(paymentMethods[e.key] ?? e.key, e.value, color: pal[i % pal.length]),
                        ]),
                      ],
                    ]),
                  ).reveal(3),
                  AureaCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const CardTitle(eyebrow: 'Producción', title: 'Por profesional'),
                      if (byStaff.isEmpty)
                        Text('Sin datos', style: TextStyle(color: c.muted))
                      else
                        BarChart(items: [for (final e in byStaff.entries) BarItem(e.key.split(' ').first, e.value)], money: true, height: 180),
                    ]),
                  ).reveal(4),
                ]),
              ),
            ]);
          },
        ),
      ]),
    );
  }

  void _openClosing(BuildContext context, Map<String, DailySummary> summaries) {
    final today = summaries[dayKey(DateTime.now())];
    showAureaModal(
      context,
      eyebrow: formatLongDate(DateTime.now()),
      title: 'Cierre del día',
      builder: (context) {
        final c = context.au;
        final rows = <(String, String)>[
          ('Citas atendidas', '${today?.appointments ?? 0}'),
          ('Inasistencias', '${today?.noShows ?? 0}'),
          for (final m in paymentMethods.entries) (m.value, formatCop((today?.byMethod[m.key] ?? 0).toInt())),
          ('Extras vendidos', formatCop(today?.extras ?? 0)),
        ];
        return ModalBody(
          actions: [
            AureaButton(icon: AI.printer, label: 'Imprimir', onPressed: () => web.window.print()),
            AureaButton.gold(label: 'Listo', onPressed: () => Navigator.pop(context)),
          ],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: CountUp(today?.income ?? 0, format: CountFormat.cop, style: context.at.d(48, color: c.gold))),
            Center(child: Text('Total cobrado hoy', style: TextStyle(color: c.muted))),
            const SizedBox(height: 20),
            for (final (k, v) in rows)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                child: Row(children: [
                  Expanded(child: Text(k, style: TextStyle(color: c.ink2))),
                  Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: AureaText.tabular)),
                ]),
              ),
            const SizedBox(height: 12),
            Text('Cuenta el efectivo de la caja y compáralo con el total en efectivo.', style: TextStyle(fontSize: 12.5, color: c.muted)),
          ]),
        );
      },
    );
  }
}
