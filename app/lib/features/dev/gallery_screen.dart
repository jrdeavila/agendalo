import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../core/widgets/step_progress.dart';
import '../../shell/overlays.dart';

/// /dev/gallery (solo debug): todos los componentes del kit Aurea en claro y oscuro.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  bool _dark = false;
  int _step = 1;
  String _tab = 'a';
  bool _sel = true;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildTheme(_dark ? Brightness.dark : Brightness.light),
      child: Builder(builder: (context) {
        final c = context.au;
        Widget section(String title, Widget child) => Padding(
              padding: const EdgeInsets.only(bottom: 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Eyebrow(title),
                const SizedBox(height: 12),
                child,
              ]),
            );
        return Scaffold(
          backgroundColor: c.bg,
          body: Stack(children: [
            AureaBackground(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        AureaButton.icon(AI.chevleft, tooltip: 'Volver', onPressed: () => context.go('/')),
                        const SizedBox(width: 12),
                        Expanded(child: Text('Galería Aurea', style: context.at.d(40))),
                        AureaButton.icon(_dark ? AI.sun : AI.moon, tooltip: 'Tema', onPressed: () => setState(() => _dark = !_dark)),
                      ]),
                      const SizedBox(height: 24),
                      section(
                        'Botones',
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          AureaButton.gold(label: 'Dorado', icon: AI.plus, onPressed: () => showToast('Toast de éxito', tone: Tone.ok)),
                          AureaButton(label: 'Normal', icon: AI.edit, onPressed: () => showToast('Información')),
                          AureaButton(label: 'Ghost', kind: ButtonKind.ghost, onPressed: () {}),
                          AureaButton(label: 'Pequeño', small: true, onPressed: () {}),
                          AureaButton.gold(label: 'Cargando', loading: true, onPressed: () {}),
                          AureaButton.icon(AI.bell, tooltip: 'Con insignia', badge: 3, onPressed: () {}),
                          AureaButton(label: 'Modal', onPressed: () => confirmDialog(context, title: 'Confirmar', message: 'Modal con aparición pop.')),
                          AureaButton(
                            label: 'Panel lateral',
                            onPressed: () => showSideDrawer(context, eyebrow: 'Detalle', builder: (_) => const Padding(padding: EdgeInsets.all(20), child: Text('Contenido'))),
                          ),
                        ]),
                      ),
                      section(
                        'Chips, teclas y estados',
                        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          for (final t in Tone.values) StatusChip(t.name, tone: t),
                          const Kbd('Ctrl K'),
                          const LiveDot(),
                          const LiveDot(off: true),
                          const GoldSpinner(),
                        ]),
                      ),
                      section(
                        'KPIs',
                        GridCols(cols: 4, children: const [
                          StatTile(label: 'Ingresos de hoy', value: 485000, icon: AI.cash, format: CountFormat.cop, detail: '+12 % vs. promedio'),
                          StatTile(label: 'Citas', value: 14, icon: AI.calendar, detail: '9 atendidas'),
                          StatTile(label: 'Ocupación', value: 72.5, icon: AI.clock, format: CountFormat.pct),
                          StatTile(label: 'Duración', value: 45, icon: AI.scissors, format: CountFormat.minutes),
                        ]),
                      ),
                      section(
                        'Tarjetas',
                        SplitRow(
                          left: GoldEdgeCard(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const Eyebrow('Borde dorado'),
                                GoldText('Brillo dorado', shimmer: true, style: context.at.d(36, weight: FontWeight.w600)),
                              ]),
                            ),
                          ),
                          right: AureaCard(
                            hover: true,
                            child: Row(spacing: 12, children: [
                              const Sparkle(child: InitialsAvatar('Kevin Ospino', size: 48, ring: true)),
                              Expanded(child: Text('Tarjeta con hover', style: context.at.d(22))),
                            ]),
                          ),
                        ),
                      ),
                      section(
                        'Gráficos',
                        SplitRow(
                          left: AureaCard(
                            child: LineChart(values: const [120, 180, 90, 240, 310, 280, 350, 300, 410, 380], labels: List.generate(10, (i) => '${i + 1} dic')),
                          ),
                          right: AureaCard(
                            child: Column(children: [
                              const DonutChart(items: [BarItem('Efectivo', 60), BarItem('Nequi', 25), BarItem('Daviplata', 15)], center: '100', sub: 'cobros'),
                              const SizedBox(height: 12),
                              BarChart(items: const [BarItem('Andrés', 820000), BarItem('Kevin', 610000), BarItem('Valentina', 450000)], money: true, height: 160),
                            ]),
                          ),
                        ),
                      ),
                      section(
                        'Formularios',
                        AureaCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                            StepProgress(step: _step, total: 3, labels: const ['Negocio', 'Contacto', 'Cuenta']),
                            Row(spacing: 8, children: [
                              AureaButton(label: 'Anterior', small: true, onPressed: () => setState(() => _step = (_step - 1).clamp(0, 2))),
                              AureaButton(label: 'Siguiente', small: true, onPressed: () => setState(() => _step = (_step + 1).clamp(0, 2))),
                            ]),
                            GlowTextField(label: 'Nombre', icon: AI.user, validator: (v) => v.isEmpty ? 'Escribe tu nombre' : null),
                            Wrap(spacing: 8, children: [
                              SelectTile(label: 'Corte clásico', subtitle: r'$ 25.000 · 30 min', selected: _sel, onTap: () => setState(() => _sel = !_sel)),
                              SelectTile(label: 'Barba', selected: !_sel, onTap: () => setState(() => _sel = !_sel)),
                            ]),
                            SegmentedTabs<String>(tabs: const [('a', 'Ingresos'), ('b', 'Servicios'), ('c', 'Equipo')], value: _tab, onChanged: (v) => setState(() => _tab = v)),
                          ]),
                        ),
                      ),
                      section(
                        'Estados',
                        SplitRow(
                          left: const EmptyView(title: 'Sin citas', message: 'Agenda la primera.', icon: AI.calendar),
                          right: ErrorView(error: 'permission-denied', onRetry: () {}),
                        ),
                      ),
                      section('Cargando', const LoadingView()),
                    ]),
                  ),
                ),
              ),
            ),
            ToastHost(key: toastHostKey, bottomOffset: 24),
          ]),
        );
      }),
    );
  }
}
