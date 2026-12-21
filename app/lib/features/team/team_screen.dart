import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/media/cloudinary.dart';
import '../../core/media/image_upload_field.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/summaries_repo.dart';
import '../../data/session.dart';
import '../../domain/metrics.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';

/// Festivos de Colombia próximos (Ley Emiliani ya aplicada).
const _holidays = [
  ('2026-12-08', 'Inmaculada Concepción'),
  ('2026-12-25', 'Navidad'),
  ('2027-01-01', 'Año Nuevo'),
  ('2027-01-11', 'Reyes Magos'),
  ('2027-03-22', 'San José'),
  ('2027-03-25', 'Jueves Santo'),
  ('2027-03-26', 'Viernes Santo'),
  ('2027-05-01', 'Día del Trabajo'),
];

class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final bp = Bp.of(context);
    final staffAsync = ref.watch(staffProvider);
    final services = ref.watch(servicesProvider).value ?? const [];
    final exceptions = [...?ref.watch(exceptionsProvider).value]..sort((a, b) => a.date.compareTo(b.date));
    final todayKey = dayKey(DateTime.now());
    final upcoming = exceptions.where((e) => e.date.compareTo(todayKey) >= 0).toList();
    final map = ref.watch(summariesProvider).value ?? const {};
    final series = dailySeries(map, DateTime.now(), 30);
    final byStaff = sumMaps(series.map((d) => d.byStaff));

    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        Row(children: [
          Expanded(child: Text('Cada profesional con sus servicios y su horario semanal.', style: TextStyle(color: c.muted))),
          AureaButton.gold(icon: AI.userplus, label: bp.sm ? 'Agregar profesional' : null, tooltip: 'Agregar profesional', onPressed: () => openStaffEditor(context, null)),
        ]).reveal(0),
        AsyncValueView<List<StaffMember>>(
          value: staffAsync,
          onRetry: () => ref.invalidate(staffProvider),
          isEmpty: (l) => l.isEmpty,
          empty: EmptyView(
            icon: AI.users,
            title: 'Aún no hay equipo',
            message: 'Agrega a cada barbero o esteticista con su horario.',
            actionLabel: 'Agregar profesional',
            onAction: () => openStaffEditor(context, null),
          ),
          data: (staff) => GridCols(
            cols: bp.pick(1, md: 2, xl: 3),
            gap: 20,
            children: [
              for (final (i, s) in staff.indexed)
                AureaCard(
                  hover: true,
                  onTap: () => openStaffEditor(context, s),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(spacing: 14, children: [
                      Sparkle(child: PersonAvatar(s.name, photo: s.photo, size: 56, ring: s.active)),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.name, style: context.at.d(24, height: 1.1)),
                          Text(s.role.isEmpty ? 'Profesional' : s.role, style: TextStyle(color: c.muted, fontSize: 13)),
                        ]),
                      ),
                      StatusChip(s.active ? 'Activo' : 'Inactivo', tone: s.active ? Tone.ok : Tone.muted),
                    ]),
                    const SizedBox(height: 16),
                    Row(spacing: 8, children: [
                      Expanded(
                        child: Tile(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('PRODUCCIÓN 30 D', style: context.at.label),
                            CountUp(byStaff[s.id] ?? 0, format: CountFormat.cop, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                      Expanded(
                        child: Tile(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('HORAS / SEMANA', style: context.at.label),
                            Text(
                              '${(s.weekly.values.expand((b) => b).fold<int>(0, (t, b) => t + b.minutes) / 60).toStringAsFixed(0)} h',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    _WeekStrip(staff: s),
                    const SizedBox(height: 14),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final sv in services.where((x) => s.serviceIds.contains(x.id))) StatusChip(sv.name, dot: false),
                      if (s.serviceIds.isEmpty) Text('Sin servicios asignados', style: TextStyle(fontSize: 12, color: c.warn)),
                    ]),
                  ]),
                ).reveal(i + 1),
            ],
          ),
        ),
        // Excepciones
        AureaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CardTitle(
              eyebrow: 'Calendario',
              title: 'Festivos, cierres y horarios especiales',
              trailing: AureaButton(icon: AI.plus, label: 'Agregar', small: true, onPressed: () => openExceptionEditor(context, ref)),
            ),
            Builder(builder: (context) {
              final missing = _holidays.where((h) => h.$1.compareTo(todayKey) >= 0 && !exceptions.any((e) => e.date == h.$1 && e.staffId == null)).take(4).toList();
              if (missing.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Tile(
                  child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    AIcon(AI.sparkle, size: 16, color: c.gold),
                    Text('Festivos próximos sin marcar:', style: TextStyle(fontSize: 13, color: c.ink2)),
                    for (final (date, label) in missing)
                      AureaButton(
                        small: true,
                        icon: AI.plus,
                        label: '${formatShortDate(parseDayKey(date))} · $label',
                        onPressed: () async {
                          await CatalogRepo(requireBiz(ref)).saveException(ScheduleException(id: '', date: date, label: label), isNew: true);
                          showToast('$label marcado como cerrado.', tone: Tone.ok);
                        },
                      ),
                  ]),
                ),
              );
            }),
            if (upcoming.isEmpty)
              const EmptyView(card: false, icon: AI.calendar, title: 'Sin excepciones próximas', message: 'Marca festivos, vacaciones o días con horario especial.')
            else
              DenseTable(
                columns: const [
                  DenseColumn('Fecha', flex: 2),
                  DenseColumn('Motivo', flex: 2),
                  DenseColumn('Aplica a', flex: 2),
                  DenseColumn('Horario', flex: 2),
                  DenseColumn.fixed('', 56),
                ],
                rows: [
                  for (final e in upcoming)
                    [
                      Text(formatDayTitle(parseDayKey(e.date))),
                      Text(e.label.isEmpty ? '—' : e.label),
                      Text(e.staffId == null
                          ? 'Todo el negocio'
                          : (staffAsync.value?.where((s) => s.id == e.staffId).firstOrNull?.name ?? 'Profesional')),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: e.closed
                            ? const StatusChip('Cerrado', tone: Tone.bad)
                            : StatusChip(e.blocks.map((b) => '${TimeBlock.fmt(b.start)}–${TimeBlock.fmt(b.end)}').join(' · '), tone: Tone.warn),
                      ),
                      AureaButton.icon(
                        AI.trash,
                        kind: ButtonKind.ghost,
                        small: true,
                        tooltip: 'Quitar',
                        onPressed: () async {
                          await CatalogRepo(requireBiz(ref)).deleteException(e.id);
                          showToast('Excepción eliminada.', tone: Tone.info);
                        },
                      ),
                    ],
                ],
              ),
          ]),
        ).reveal(8),
      ]),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.staff});
  final StaffMember staff;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Row(spacing: 4, children: [
      for (final (i, k) in weekdayKeys.indexed)
        Expanded(
          child: Tooltip(
            message: (staff.weekly[k] ?? const []).isEmpty
                ? '${weekdayLabels[i]}: no atiende'
                : '${weekdayLabels[i]}: ${staff.weekly[k]!.map((b) => '${TimeBlock.fmt(b.start)}–${TimeBlock.fmt(b.end)}').join(', ')}',
            child: Column(spacing: 4, children: [
              Text(weekdayLabels[i].substring(0, 1), style: TextStyle(fontSize: 11, color: c.muted)),
              Container(
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: (staff.weekly[k] ?? const []).isEmpty ? c.line : null,
                  gradient: (staff.weekly[k] ?? const []).isEmpty ? null : LinearGradient(colors: [c.gold1, c.gold2]),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}

// ================================================================== EDITOR DE PROFESIONAL

Future<void> openStaffEditor(BuildContext context, StaffMember? s) => showAureaModal(
      context,
      eyebrow: 'Equipo',
      title: s == null ? 'Nuevo profesional' : s.name,
      maxWidth: 720,
      builder: (_) => _StaffForm(staff: s),
    );

class _StaffForm extends ConsumerStatefulWidget {
  const _StaffForm({this.staff});
  final StaffMember? staff;

  @override
  ConsumerState<_StaffForm> createState() => _StaffFormState();
}

class _StaffFormState extends ConsumerState<_StaffForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.staff?.name);
  late final _role = TextEditingController(text: widget.staff?.role);
  late final Set<String> _services = {...?widget.staff?.serviceIds};
  late final Map<String, List<TimeBlock>> _weekly = {
    for (final k in weekdayKeys)
      k: [...(widget.staff?.weekly[k] ?? (widget.staff == null && k != 'dom' ? const [TimeBlock(9 * 60, 12 * 60), TimeBlock(14 * 60, 19 * 60)] : const <TimeBlock>[]))],
  };
  late bool _active = widget.staff?.active ?? true;
  late String? _photo = widget.staff?.photo;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    super.dispose();
  }

  String? _scheduleError() {
    for (final (i, k) in weekdayKeys.indexed) {
      final blocks = [..._weekly[k]!]..sort((a, b) => a.start.compareTo(b.start));
      for (var j = 0; j < blocks.length; j++) {
        if (blocks[j].end <= blocks[j].start) return '${weekdayLabels[i]}: la hora final debe ser mayor que la inicial.';
        if (j > 0 && blocks[j].start < blocks[j - 1].end) return '${weekdayLabels[i]}: hay bloques que se cruzan.';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final services = ref.watch(servicesProvider).value ?? const [];
    final error = _scheduleError();
    return ModalBody(
      actions: [
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Guardar',
          icon: AI.check,
          loading: _saving,
          onPressed: error != null
              ? null
              : () async {
                  if (!_form.currentState!.validate()) return;
                  setState(() => _saving = true);
                  final st = StaffMember(
                    id: widget.staff?.id ?? '',
                    name: _name.text.trim(),
                    role: _role.text.trim(),
                    photo: _photo,
                    serviceIds: _services.toList(),
                    active: _active,
                    weekly: {for (final e in _weekly.entries) e.key: ([...e.value]..sort((a, b) => a.start.compareTo(b.start)))},
                  );
                  try {
                    await CatalogRepo(requireBiz(ref)).saveStaff(st, isNew: widget.staff == null);
                    if (context.mounted) Navigator.pop(context);
                    showToast('Horario de ${st.firstName} guardado.', tone: Tone.ok);
                  } catch (e) {
                    showToast('No se pudo guardar: $e', tone: Tone.bad);
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
        ),
      ],
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Expanded(child: GlowTextField(label: 'Nombre', icon: AI.user, controller: _name, validator: (v) => Validators.required(v, 'Escribe el nombre'))),
            Expanded(child: GlowTextField(label: 'Cargo', icon: AI.badge, controller: _role, hint: 'Barbero, esteticista…')),
          ]),
          const SizedBox(height: 20),
          FormSection(
            label: 'Foto',
            child: ListenableBuilder(
              listenable: _name,
              builder: (context, _) => ImageUploadField(
                value: _photo,
                circle: true,
                size: 64,
                placeholderName: _name.text,
                folder: uploadFolder(requireBiz(ref), 'staff'),
                onChanged: (url) => setState(() => _photo = url),
              ),
            ),
          ),
          const SizedBox(height: 20),
          FormSection(
            label: 'Servicios que presta',
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in services)
                SelectTile(
                  dense: true,
                  label: s.name,
                  selected: _services.contains(s.id),
                  onTap: () => setState(() => _services.contains(s.id) ? _services.remove(s.id) : _services.add(s.id)),
                ),
            ]),
          ),
          FormSection(
            label: 'Horario semanal',
            child: Column(spacing: 6, children: [
              for (final (i, k) in weekdayKeys.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _weekly[k]!.isEmpty ? c.surface2 : c.surface,
                    borderRadius: BorderRadius.circular(ARadius.tile),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    SizedBox(
                      width: 108,
                      child: Row(children: [
                        Switch(
                          value: _weekly[k]!.isNotEmpty,
                          onChanged: (on) => setState(() => _weekly[k] = on ? [const TimeBlock(9 * 60, 18 * 60)] : []),
                        ),
                        const SizedBox(width: 4),
                        Text(weekdayLabels[i].substring(0, 3), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    Expanded(
                      child: _weekly[k]!.isEmpty
                          ? Text('No atiende', style: TextStyle(color: c.muted, fontSize: 13))
                          : Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                              for (final (j, b) in _weekly[k]!.indexed)
                                _BlockEditor(
                                  block: b,
                                  onChanged: (nb) => setState(() => _weekly[k]![j] = nb),
                                  onRemove: () => setState(() => _weekly[k]!.removeAt(j)),
                                ),
                              if (_weekly[k]!.length < 3)
                                AureaButton.icon(
                                  AI.plus,
                                  small: true,
                                  kind: ButtonKind.ghost,
                                  tooltip: 'Agregar bloque',
                                  onPressed: () => setState(() {
                                    final last = _weekly[k]!.last.end;
                                    _weekly[k]!.add(TimeBlock(last + 60 > 22 * 60 ? last : last + 60, (last + 240).clamp(0, 23 * 60)));
                                  }),
                                ),
                            ]),
                    ),
                  ]),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() {
                    final mon = _weekly['lun']!;
                    for (final k in weekdayKeys.skip(1).take(5)) {
                      _weekly[k] = [...mon];
                    }
                  }),
                  child: const Text('Copiar horario del lunes a martes–sábado'),
                ),
              ),
            ]),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(spacing: 8, children: [AIcon(AI.alert, size: 16, color: c.bad), Expanded(child: Text(error, style: TextStyle(color: c.bad)))]),
            ).pop(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: const Text('Activo'),
            subtitle: Text('Los inactivos no reciben citas nuevas.', style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ]),
      ),
    );
  }
}

class _BlockEditor extends StatelessWidget {
  const _BlockEditor({required this.block, required this.onChanged, required this.onRemove});
  final TimeBlock block;
  final ValueChanged<TimeBlock> onChanged;
  final VoidCallback onRemove;

  static final _times = [for (var m = 5 * 60; m <= 23 * 60; m += 30) m];

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    Widget pick(int value, ValueChanged<int> on) => DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: _times.contains(value) ? value : null,
            hint: Text(TimeBlock.fmt(value)),
            isDense: true,
            borderRadius: BorderRadius.circular(12),
            style: TextStyle(fontSize: 13.5, color: c.ink, fontFeatures: AureaText.tabular),
            items: [for (final t in _times) DropdownMenuItem(value: t, child: Text(TimeBlock.fmt(t)))],
            onChanged: (v) => v == null ? null : on(v),
          ),
        );
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 2),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.lineStrong)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        pick(block.start, (v) => onChanged(TimeBlock(v, block.end))),
        Text('–', style: TextStyle(color: c.muted)),
        pick(block.end, (v) => onChanged(TimeBlock(block.start, v))),
        IconButton(
          tooltip: 'Quitar bloque',
          visualDensity: VisualDensity.compact,
          onPressed: onRemove,
          icon: AIcon(AI.close, size: 14, color: c.muted),
        ),
      ]),
    );
  }
}

// ================================================================== EXCEPCIÓN

Future<void> openExceptionEditor(BuildContext context, WidgetRef ref) => showAureaModal(
      context,
      eyebrow: 'Calendario',
      title: 'Nueva excepción',
      maxWidth: 560,
      builder: (_) => const _ExceptionForm(),
    );

class _ExceptionForm extends ConsumerStatefulWidget {
  const _ExceptionForm();

  @override
  ConsumerState<_ExceptionForm> createState() => _ExceptionFormState();
}

class _ExceptionFormState extends ConsumerState<_ExceptionForm> {
  DateTime _date = bogotaMidnight(DateTime.now().add(const Duration(days: 1)));
  String? _staffId;
  bool _closed = true;
  TimeBlock _block = const TimeBlock(9 * 60, 13 * 60);
  final _label = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final staff = ref.watch(staffProvider).value ?? const [];
    return ModalBody(
      actions: [
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Guardar',
          icon: AI.check,
          loading: _saving,
          onPressed: () async {
            setState(() => _saving = true);
            try {
              await CatalogRepo(requireBiz(ref)).saveException(
                ScheduleException(
                  id: '',
                  date: dayKey(_date),
                  staffId: _staffId,
                  closed: _closed,
                  blocks: _closed ? const [] : [_block],
                  label: _label.text.trim(),
                ),
                isNew: true,
              );
              if (context.mounted) Navigator.pop(context);
              showToast('Excepción guardada para ${formatDayTitle(_date).toLowerCase()}.', tone: Tone.ok);
            } catch (e) {
              showToast('No se pudo guardar: $e', tone: Tone.bad);
            } finally {
              if (mounted) setState(() => _saving = false);
            }
          },
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FormSection(
          label: 'Fecha',
          child: Align(
            alignment: Alignment.centerLeft,
            child: AureaButton(
              icon: AI.calendar,
              label: formatLongDate(_date),
              onPressed: () async {
                final b = toBogota(_date);
                final d = await showDatePicker(
                  context: context,
                  initialDate: DateTime(b.year, b.month, b.day),
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime.now().add(const Duration(days: 400)),
                  locale: const Locale('es', 'CO'),
                );
                if (d != null) setState(() => _date = bogotaInstant(d.year, d.month, d.day));
              },
            ),
          ),
        ),
        FormSection(
          label: 'Aplica a',
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            SelectTile(dense: true, icon: AI.store, label: 'Todo el negocio', selected: _staffId == null, onTap: () => setState(() => _staffId = null)),
            for (final s in staff)
              SelectTile(dense: true, icon: AI.user, label: s.name, selected: _staffId == s.id, onTap: () => setState(() => _staffId = s.id)),
          ]),
        ),
        FormSection(
          label: 'Tipo',
          child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SelectTile(dense: true, icon: AI.ban, label: 'Cerrado todo el día', selected: _closed, onTap: () => setState(() => _closed = true)),
            SelectTile(dense: true, icon: AI.clock, label: 'Horario especial', selected: !_closed, onTap: () => setState(() => _closed = false)),
            if (!_closed) _BlockEditor(block: _block, onChanged: (b) => setState(() => _block = b), onRemove: () => setState(() => _closed = true)),
          ]),
        ),
        GlowTextField(label: 'Motivo', icon: AI.edit, controller: _label, hint: 'Ej: Vacaciones, Navidad, capacitación'),
      ]),
    );
  }
}
