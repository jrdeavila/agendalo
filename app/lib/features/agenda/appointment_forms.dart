import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/clients_repo.dart';
import '../../data/session.dart';
import '../../domain/checkout.dart';
import '../../domain/rebook.dart';
import '../../domain/slots.dart';
import '../../shell/overlays.dart';

String _errorText(Object e) => e is SlotTaken || e is ClientExists ? '$e' : 'No se pudo guardar: $e';

// ================================================================== NUEVA CITA

Future<void> openNewAppointment(
  BuildContext context,
  WidgetRef ref, {
  Client? client,
  DateTime? day,
  String? staffId,
  int? startMinute,
}) =>
    showAureaModal(
      context,
      eyebrow: 'Agenda',
      title: 'Nueva cita',
      maxWidth: 680,
      builder: (_) => _NewAppointmentForm(client: client, day: day, staffId: staffId, startMinute: startMinute),
    );

class _NewAppointmentForm extends ConsumerStatefulWidget {
  const _NewAppointmentForm({this.client, this.day, this.staffId, this.startMinute});
  final Client? client;
  final DateTime? day;
  final String? staffId;
  final int? startMinute;

  @override
  ConsumerState<_NewAppointmentForm> createState() => _NewAppointmentFormState();
}

class _NewAppointmentFormState extends ConsumerState<_NewAppointmentForm> {
  final _form = GlobalKey<FormState>();
  final _search = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();

  Client? _client;
  bool _newClient = false;
  final _services = <String>{};
  final _addons = <String>{};
  String? _staffId;
  late DateTime _day = bogotaMidnight(widget.day ?? DateTime.now());
  int? _minute;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _client = widget.client;
    _staffId = widget.staffId;
    _minute = widget.startMinute;
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_search, _name, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(List<Service> services, List<Addon> addons, List<StaffMember> staff) async {
    setState(() => _error = null);
    final okForm = _form.currentState?.validate() ?? true;
    String? problem;
    if (_client == null && !_newClient) problem = 'Elige un cliente o crea uno nuevo.';
    if (_services.isEmpty) problem ??= 'Elige al menos un servicio.';
    if (_staffId == null) problem ??= 'Elige el profesional.';
    if (_minute == null) problem ??= 'Elige la hora.';
    if (!okForm || problem != null) {
      setState(() => _error = problem);
      return;
    }
    final selServices = services.where((s) => _services.contains(s.id)).toList();
    final selAddons = addons.where((a) => _addons.contains(a.id)).map((a) => AddonLine.fromMap(a.toLine())).toList();
    final st = staff.firstWhere((s) => s.id == _staffId);
    final name = _client?.name ?? _name.text.trim();
    final phone = _client?.phone ?? normalizeColombianMobile(_phone.text)!;
    final start = _day.add(Duration(minutes: _minute!));

    setState(() => _saving = true);
    try {
      await AppointmentsRepo(requireBiz(ref)).create(
        clientName: name,
        clientPhone: phone,
        staff: st,
        services: selServices,
        addons: selAddons,
        start: start,
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showToast('Cita agendada: ${name.split(' ').first} · ${formatDayTitle(start)}, ${formatHour(start)}.', tone: Tone.ok);
    } catch (e) {
      setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final services = (ref.watch(servicesProvider).value ?? const []).where((s) => s.active).toList();
    final addons = (ref.watch(addonsProvider).value ?? const []).where((a) => a.active).toList();
    final staff = (ref.watch(staffProvider).value ?? const []).where((s) => s.active).toList();
    final clients = ref.watch(clientsProvider).value ?? const [];

    final selServices = services.where((s) => _services.contains(s.id)).toList();
    final selAddons = addons.where((a) => _addons.contains(a.id)).map((a) => AddonLine.fromMap(a.toLine())).toList();
    final duration = totalDuration(selServices, selAddons);
    final totals = computeTotals(services: selServices, addons: selAddons, custom: const []);
    final eligible = staff.where((s) => _services.every(s.serviceIds.contains)).toList();
    if (_staffId != null && !eligible.any((s) => s.id == _staffId)) _staffId = null;

    return ModalBody(
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8, top: 6),
          child: Text(
            duration == 0 ? 'Sin servicios' : '${formatDuration(duration)} · ${formatCop(totals.total)}',
            style: TextStyle(color: c.muted, fontFeatures: AureaText.tabular),
          ),
        ),
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Agendar cita',
          icon: AI.check,
          loading: _saving,
          onPressed: () => _save(services, addons, staff),
        ),
      ],
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // ---------- Cliente
          FormSection(
            label: 'Cliente',
            trailing: _client == null
                ? TextButton(
                    onPressed: () => setState(() => _newClient = !_newClient),
                    child: Text(_newClient ? 'Buscar existente' : '+ Cliente nuevo'),
                  )
                : null,
            child: _client != null
                ? _ClientChip(client: _client!, onClear: () => setState(() => _client = null))
                : _newClient
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                        Expanded(
                          child: GlowTextField(
                            label: 'Nombre',
                            icon: AI.user,
                            controller: _name,
                            validator: (v) => Validators.required(v, '¿Cómo se llama?'),
                          ),
                        ),
                        Expanded(
                          child: GlowTextField(
                            label: 'Celular',
                            icon: AI.phone,
                            prefixText: '+57 ',
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [ColombianPhoneFormatter()],
                            validator: Validators.phone,
                          ),
                        ),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        GlowTextField(label: 'Buscar por nombre o celular', icon: AI.search, controller: _search),
                        if (_search.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          ...clients
                              .where((cl) =>
                                  cl.name.toLowerCase().contains(_search.text.trim().toLowerCase()) ||
                                  cl.phone.contains(_search.text.replaceAll(' ', '')))
                              .take(5)
                              .map((cl) => NavItem(
                                    leading: InitialsAvatar(cl.name, size: 32),
                                    icon: null,
                                    label: cl.name,
                                    subtitle: formatPhoneDigits(cl.phone.replaceFirst('+57', '')),
                                    selected: false,
                                    onTap: () => setState(() => _client = cl),
                                  )),
                        ],
                      ]),
          ),
          // ---------- Servicios
          FormSection(
            label: 'Servicios',
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in services)
                SelectTile(
                  label: s.name,
                  subtitle: '${formatCop(s.price)} · ${formatDuration(s.duration)}',
                  selected: _services.contains(s.id),
                  onTap: () => setState(() {
                    _services.contains(s.id) ? _services.remove(s.id) : _services.add(s.id);
                    _minute = null;
                  }),
                ),
            ]),
          ),
          if (addons.isNotEmpty)
            FormSection(
              label: 'Extras con costo adicional',
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in addons)
                  SelectTile(
                    dense: true,
                    icon: AI.plus,
                    label: a.name,
                    subtitle: '+${formatCop(a.price)}${a.extraMinutes > 0 ? ' · +${a.extraMinutes} min' : ''}',
                    selected: _addons.contains(a.id),
                    onTap: () => setState(() {
                      _addons.contains(a.id) ? _addons.remove(a.id) : _addons.add(a.id);
                      _minute = null;
                    }),
                  ),
              ]),
            ),
          // ---------- Profesional, día y hora
          SlotPicker(
            staff: eligible,
            staffId: _staffId,
            day: _day,
            minute: _minute,
            duration: duration,
            onStaff: (id) => setState(() {
              _staffId = id;
              _minute = null;
            }),
            onDay: (d) => setState(() {
              _day = d;
              _minute = null;
            }),
            onMinute: (m) => setState(() => _minute = m),
          ),
          GlowTextField(label: 'Notas (opcional)', icon: AI.edit, controller: _notes, hint: 'Ej: quiere el degradado más bajo'),
          _ErrorLine(_error),
        ]),
      ),
    );
  }
}

class _ClientChip extends StatelessWidget {
  const _ClientChip({required this.client, required this.onClear});
  final Client client;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Tile(
      child: Row(spacing: 12, children: [
        InitialsAvatar(client.name, size: 40),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(client.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${formatPhoneDigits(client.phone.replaceFirst('+57', ''))} · ${client.visitCount} visitas',
                style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        ),
        StatusChip(client.tier, tone: client.tier == 'VIP' ? Tone.gold : (client.tier == 'Nuevo' ? Tone.info : Tone.ok)),
        AureaButton(label: 'Cambiar', small: true, onPressed: onClear),
      ]),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.error);
  final String? error;

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: Motion.medium,
        curve: Motion.gem,
        child: error == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.au.badBg, borderRadius: BorderRadius.circular(ARadius.tile)),
                  child: Row(spacing: 8, children: [
                    AIcon(AI.alert, size: 16, color: context.au.bad),
                    Expanded(child: Text(error!, style: TextStyle(color: context.au.bad, fontSize: 13.5))),
                  ]),
                ),
              ).pop(),
      );
}

// ================================================================== SELECTOR DE HORARIO

/// Profesional + día (14 días) + horas libres calculadas (horario − excepciones − ocupado).
class SlotPicker extends ConsumerWidget {
  const SlotPicker({
    super.key,
    required this.staff,
    required this.staffId,
    required this.day,
    required this.minute,
    required this.duration,
    required this.onStaff,
    required this.onDay,
    required this.onMinute,
    this.ignoreApptId,
  });

  final List<StaffMember> staff;
  final String? staffId;
  final DateTime day;
  final int? minute;
  final int duration;
  final ValueChanged<String> onStaff;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<int> onMinute;
  final String? ignoreApptId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final now = DateTime.now();
    final today = bogotaMidnight(now);
    final dk = dayKey(day);
    final exceptions = ref.watch(exceptionsProvider).value ?? const [];
    final busy = ref.watch(busySlotsProvider(dk)).value ?? const [];
    final st = staff.where((s) => s.id == staffId).firstOrNull;

    Widget slots() {
      if (st == null) return Text('Elige primero el profesional.', style: TextStyle(color: c.muted));
      if (duration == 0) return Text('Elige primero los servicios.', style: TextStyle(color: c.muted));
      final blocks = blocksForDay(st, dk, exceptions);
      final ex = exceptions.where((e) => e.date == dk && (e.staffId == null || e.staffId == st.id)).firstOrNull;
      final free = freeStarts(
        blocks: blocks,
        busy: busy,
        staffId: st.id,
        duration: duration,
        notBefore: dk == dayKey(now) ? minuteOfDay(now) + 10 : null,
        ignoreApptId: ignoreApptId,
      );
      if (free.isEmpty) {
        return Tile(
          child: Row(spacing: 8, children: [
            AIcon(AI.clock, size: 16, color: c.warn),
            Expanded(
              child: Text(
                ex != null && ex.closed
                    ? 'Cerrado: ${ex.label.isEmpty ? 'día no laborable' : ex.label}.'
                    : (blocks.isEmpty ? '${st.firstName} no atiende este día.' : 'Sin horarios libres este día para ${formatDuration(duration)}.'),
                style: TextStyle(color: c.ink2),
              ),
            ),
          ]),
        );
      }
      final groups = {
        'Mañana': free.where((m) => m < 12 * 60).toList(),
        'Tarde': free.where((m) => m >= 12 * 60 && m < 18 * 60).toList(),
        'Noche': free.where((m) => m >= 18 * 60).toList(),
      };
      return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
        if (ex != null && !ex.closed)
          StatusChip('Horario especial: ${ex.label.isEmpty ? 'ajustado' : ex.label}', tone: Tone.warn),
        for (final g in groups.entries)
          if (g.value.isNotEmpty)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.key, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final m in g.value)
                  SelectTile(
                    dense: true,
                    label: formatHour(day.add(Duration(minutes: m))),
                    selected: minute == m,
                    onTap: () => onMinute(m),
                  ),
              ]),
            ]),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FormSection(
        label: 'Profesional',
        child: staff.isEmpty
            ? Text('Nadie del equipo presta todos esos servicios.', style: TextStyle(color: c.muted))
            : Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in staff)
                  SelectTile(
                    label: s.name,
                    subtitle: s.role,
                    selected: s.id == staffId,
                    onTap: () => onStaff(s.id),
                  ),
              ]),
      ),
      FormSection(
        label: 'Día',
        child: SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 21,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final d = today.add(Duration(days: i));
              final label = i == 0 ? 'Hoy' : (i == 1 ? 'Mañana' : formatWeekdayShort(d));
              return SelectTile(dense: true, label: label, selected: dayKey(d) == dk, onTap: () => onDay(d));
            },
          ),
        ),
      ),
      FormSection(label: 'Hora', child: slots()),
    ]);
  }
}

// ================================================================== REPROGRAMAR

Future<void> openReschedule(BuildContext context, WidgetRef ref, Appointment a) => showAureaModal(
      context,
      eyebrow: 'Agenda',
      title: 'Reprogramar cita',
      maxWidth: 640,
      builder: (_) => _RescheduleForm(appt: a),
    );

class _RescheduleForm extends ConsumerStatefulWidget {
  const _RescheduleForm({required this.appt});
  final Appointment appt;

  @override
  ConsumerState<_RescheduleForm> createState() => _RescheduleFormState();
}

class _RescheduleFormState extends ConsumerState<_RescheduleForm> {
  late String _staffId = widget.appt.staffId;
  late DateTime _day = bogotaMidnight(widget.appt.start);
  int? _minute;
  bool _saving = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final a = widget.appt;
    final staff = (ref.watch(staffProvider).value ?? const [])
        .where((s) => s.active && a.serviceIds.every(s.serviceIds.contains))
        .toList();
    return ModalBody(
      actions: [
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Mover cita',
          icon: AI.repeat,
          loading: _saving,
          onPressed: _minute == null
              ? null
              : () async {
                  setState(() => _saving = true);
                  try {
                    final start = _day.add(Duration(minutes: _minute!));
                    await AppointmentsRepo(requireBiz(ref))
                        .reschedule(a, newStart: start, staff: staff.firstWhere((s) => s.id == _staffId));
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    showToast('Cita movida a ${formatDayTitle(start)}, ${formatHour(start)}.', tone: Tone.ok);
                  } catch (e) {
                    setState(() => _error = _errorText(e));
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Tile(
          child: Text('${a.clientName} · ${a.servicesLabel} · ${formatDuration(a.minutes)}\n'
              'Ahora: ${formatDayTitle(a.start)}, ${formatHour(a.start)} con ${a.staffName}'),
        ),
        const SizedBox(height: 16),
        SlotPicker(
          staff: staff,
          staffId: _staffId,
          day: _day,
          minute: _minute,
          duration: a.minutes,
          ignoreApptId: a.id,
          onStaff: (id) => setState(() {
            _staffId = id;
            _minute = null;
          }),
          onDay: (d) => setState(() {
            _day = d;
            _minute = null;
          }),
          onMinute: (m) => setState(() => _minute = m),
        ),
        _ErrorLine(_error),
      ]),
    );
  }
}

// ================================================================== COBRO

Future<void> openCheckout(BuildContext context, WidgetRef ref, Appointment a) => showAureaModal(
      context,
      eyebrow: 'Cobro',
      title: 'Completar y cobrar',
      maxWidth: 620,
      builder: (_) => _CheckoutForm(appt: a),
    );

class _CheckoutForm extends ConsumerStatefulWidget {
  const _CheckoutForm({required this.appt});
  final Appointment appt;

  @override
  ConsumerState<_CheckoutForm> createState() => _CheckoutFormState();
}

class _CustomRow {
  final desc = TextEditingController();
  final price = TextEditingController();
}

class _CheckoutFormState extends ConsumerState<_CheckoutForm> {
  late final _services = widget.appt.serviceIds.toSet();
  late final _addons = widget.appt.addons.map((a) => a.id).toSet();
  final _custom = <_CustomRow>[];
  String _method = 'efectivo';
  int? _rebookChoice;
  bool _saving = false;
  bool _done = false;
  DateTime? _nextDate;
  String? _error;

  @override
  void dispose() {
    for (final r in _custom) {
      r.desc.dispose();
      r.price.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final a = widget.appt;
    final biz = ref.watch(businessProvider).value;
    final services = ref.watch(servicesProvider).value ?? const [];
    final addons = ref.watch(addonsProvider).value ?? const [];
    final selServices = services.where((s) => _services.contains(s.id)).toList();
    final selAddons = [
      ...addons.where((x) => _addons.contains(x.id)).map((x) => AddonLine.fromMap(x.toLine())),
      // extras que ya no están en el catálogo pero venían en la cita
      ...a.addons.where((x) => _addons.contains(x.id) && !addons.any((y) => y.id == x.id)),
    ];
    final custom = _custom
        .map((r) => ExtraLine(r.desc.text.trim().isEmpty ? 'Extra' : r.desc.text.trim(), parseCop(r.price.text) ?? 0))
        .toList();
    final totals = computeTotals(services: selServices, addons: selAddons, custom: custom);
    final suggested = rebookDaysFor(
      serviceDays: selServices.isEmpty ? null : selServices.first.rebookDays,
      businessDays: biz?.rebookDaysOverride,
      categoryDays: ref.watch(categoryRebookDaysProvider),
    );
    final options = {...?biz?.rebookOptions}.toList()..sort();

    if (_done) {
      return ModalBody(
        actions: [AureaButton.gold(label: 'Listo', onPressed: () => Navigator.pop(context))],
        child: Column(children: [
          const SizedBox(height: 8),
          _SuccessSeal(),
          const SizedBox(height: 16),
          Text('Cobro registrado', style: context.at.d(30)),
          const SizedBox(height: 4),
          CountUp(totals.total, format: CountFormat.cop, style: context.at.d(40, color: c.gold)),
          const SizedBox(height: 8),
          Text(
            'Le sugeriremos a ${a.clientName.split(' ').first} volver el ${_nextDate == null ? '' : formatDayTitle(_nextDate!)}.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted),
          ),
          const SizedBox(height: 16),
          AureaButton(
            icon: AI.chat,
            label: 'Enviar comprobante por WhatsApp',
            onPressed: () => openWhatsApp(
              a.clientPhone,
              'Hola ${a.clientName.split(' ').first}, gracias por visitarnos en ${biz?.name ?? 'nuestro negocio'}. '
              'Pagaste ${formatCop(totals.total)} (${paymentMethods[_method]}) por ${selServices.map((s) => s.name).join(' + ')}. ¡Te esperamos pronto!',
            ),
          ),
        ]),
      );
    }

    return ModalBody(
      actions: [
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Cobrar ${formatCop(totals.total)}',
          icon: AI.cash,
          loading: _saving,
          onPressed: selServices.isEmpty
              ? null
              : () async {
                  setState(() {
                    _saving = true;
                    _error = null;
                  });
                  try {
                    final days = _rebookChoice ?? suggested;
                    await AppointmentsRepo(requireBiz(ref)).checkout(
                      a: a,
                      services: selServices,
                      addons: selAddons,
                      custom: custom,
                      method: _method,
                      rebookDays: days,
                      clientChoiceDays: _rebookChoice,
                    );
                    setState(() {
                      _done = true;
                      _nextDate = a.start.add(Duration(days: days));
                    });
                    showToast('Cobro de ${formatCop(totals.total)} registrado (${paymentMethods[_method]}).', tone: Tone.ok);
                  } catch (e) {
                    setState(() => _error = _errorText(e));
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Tile(
          child: Row(spacing: 12, children: [
            InitialsAvatar(a.clientName, size: 40),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.clientName, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${formatHour(a.start)} · con ${a.staffName}', style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        FormSection(
          label: 'Servicios realizados',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in services.where((s) => s.active || _services.contains(s.id)))
              SelectTile(
                dense: true,
                label: s.name,
                subtitle: formatCop(s.price),
                selected: _services.contains(s.id),
                onTap: () => setState(() => _services.contains(s.id) ? _services.remove(s.id) : _services.add(s.id)),
              ),
          ]),
        ),
        FormSection(
          label: 'Extras',
          trailing: TextButton(
            onPressed: () => setState(() => _custom.add(_CustomRow())),
            child: const Text('+ Extra personalizado'),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            if (addons.isNotEmpty)
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final x in addons.where((x) => x.active || _addons.contains(x.id)))
                  SelectTile(
                    dense: true,
                    icon: AI.plus,
                    label: x.name,
                    subtitle: '+${formatCop(x.price)}',
                    selected: _addons.contains(x.id),
                    onTap: () => setState(() => _addons.contains(x.id) ? _addons.remove(x.id) : _addons.add(x.id)),
                  ),
              ]),
            for (final (i, r) in _custom.indexed)
              Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 8, children: [
                Expanded(
                  flex: 3,
                  child: GlowTextField(label: 'Descripción', controller: r.desc, hint: 'Ej: cera para peinar', onChanged: (_) => setState(() {})),
                ),
                Expanded(
                  flex: 2,
                  child: GlowTextField(
                    label: 'Valor',
                    controller: r.price,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [CopInputFormatter()],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                AureaButton.icon(AI.trash, tooltip: 'Quitar', kind: ButtonKind.ghost, onPressed: () => setState(() => _custom.removeAt(i))),
              ]).pop(),
          ]),
        ),
        FormSection(
          label: 'Método de pago',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in paymentMethods.entries)
              SelectTile(
                dense: true,
                icon: m.key == 'efectivo' ? AI.cash : (m.key == 'tarjeta' ? AI.card : AI.phone),
                label: m.value,
                selected: _method == m.key,
                onTap: () => setState(() => _method = m.key),
              ),
          ]),
        ),
        FormSection(
          label: '¿Cuándo le recordamos volver?',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            SelectTile(
              dense: true,
              icon: AI.sparkle,
              label: 'Sugerido · $suggested días',
              selected: _rebookChoice == null,
              onTap: () => setState(() => _rebookChoice = null),
            ),
            for (final d in options)
              if (d != suggested)
                SelectTile(dense: true, label: 'En $d días', selected: _rebookChoice == d, onTap: () => setState(() => _rebookChoice = d)),
          ]),
        ),
        // Totales
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ARadius.card),
            border: Border.all(color: c.lineStrong),
            gradient: LinearGradient(colors: [c.gold1.withValues(alpha: .12), c.surface2]),
          ),
          child: Column(spacing: 6, children: [
            _TotalRow('Servicios', totals.services),
            _TotalRow('Extras', totals.extras),
            Divider(color: c.line),
            Row(children: [
              const Expanded(child: Text('Total a cobrar', style: TextStyle(fontWeight: FontWeight.w600))),
              CountUp(totals.total, format: CountFormat.cop, style: context.at.d(32)),
            ]),
          ]),
        ),
        _ErrorLine(_error),
      ]),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(label, style: TextStyle(color: context.au.muted))),
        Text(formatCop(value), style: const TextStyle(fontFeatures: AureaText.tabular)),
      ]);
}

/// Sello dorado de éxito: escala con rebote + destellos.
class _SuccessSeal extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Sparkle(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (context, t, child) => Transform.scale(scale: .4 + .6 * t, child: child),
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: c.goldStops, stops: const [0, .35, .52, .68, 1]),
            boxShadow: const [BoxShadow(color: Color(0x66B98A2C), blurRadius: 28, offset: Offset(0, 10))],
          ),
          alignment: Alignment.center,
          child: const AIcon(AI.check, size: 44, color: Color(0xFF2A1D05)),
        ),
      ),
    );
  }
}

// ================================================================== DETALLE (PANEL LATERAL)

Tone statusTone(ApptStatus s) => switch (s) {
      ApptStatus.pendiente => Tone.warn,
      ApptStatus.confirmada => Tone.info,
      ApptStatus.completada => Tone.ok,
      ApptStatus.cancelada => Tone.muted,
      ApptStatus.noAsistio => Tone.bad,
    };

/// Mensaje de WhatsApp para recordar una cita.
String appointmentReminderText(Appointment a, String? businessName) =>
    'Hola ${a.clientName.split(' ').first}, te recordamos tu cita en ${businessName ?? 'nuestro negocio'} '
    '${formatDayTitle(a.start).toLowerCase()} a las ${formatHour(a.start)} (${a.servicesLabel}). ¡Te esperamos!';

/// Qué avisos ha recibido el cliente de una cita próxima.
(String, Tone) reminderStatus(Appointment a) => a.whatsappReminderAt != null
    ? ('Recordada por WhatsApp', Tone.ok)
    : a.pushDelivered
        ? ('Push enviado', Tone.ok)
        : ('Sin push', Tone.warn);

Future<void> openAppointmentDrawer(BuildContext context, WidgetRef ref, Appointment a) => showSideDrawer(
      context,
      eyebrow: 'Cita · ${a.source == 'online' ? 'reserva online' : 'agendada en el panel'}',
      builder: (_) => _AppointmentDetail(appt: a, hostContext: context),
    );

class _AppointmentDetail extends ConsumerWidget {
  const _AppointmentDetail({required this.appt, required this.hostContext});
  final Appointment appt;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final a = appt;
    final biz = ref.watch(businessProvider).value;
    final repo = AppointmentsRepo(requireBiz(ref));
    final first = a.clientName.split(' ').first;

    Future<void> act(Future<void> Function() f, String ok, {Tone tone = Tone.ok}) async {
      try {
        await f();
        if (context.mounted) Navigator.pop(context);
        showToast(ok, tone: tone);
      } catch (e) {
        showToast(_errorText(e), tone: Tone.bad);
      }
    }

    void then(void Function() f) {
      Navigator.pop(context);
      f();
    }

    final reminder = appointmentReminderText(a, biz?.name);

    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Eyebrow(formatDayTitle(a.start)),
            Text('${formatHour(a.start)} – ${formatHour(a.end)}', style: context.at.d(36)),
          ]),
        ),
        StatusChip(a.status.label, tone: statusTone(a.status)),
      ]).reveal(0),
      const SizedBox(height: 16),
      AureaCard(
        padding: const EdgeInsets.all(16),
        child: Row(spacing: 14, children: [
          Sparkle(child: InitialsAvatar(a.clientName, size: 52, ring: true)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.clientName, style: context.at.d(24)),
              Text(formatPhoneDigits(a.clientPhone.replaceFirst('+57', '')), style: TextStyle(color: c.muted, fontSize: 13)),
            ]),
          ),
          AureaButton(
            small: true,
            label: 'Ficha',
            trailingIcon: AI.chev,
            onPressed: () => then(() => hostContext.go('/panel/clientes?id=${a.clientId}')),
          ),
        ]),
      ).reveal(1),
      const SizedBox(height: 16),
      AureaCard(
        padding: const EdgeInsets.all(16),
        child: Column(spacing: 10, children: [
          _DetailRow(AI.scissors, 'Servicios', a.servicesLabel),
          if (a.addons.isNotEmpty) _DetailRow(AI.plus, 'Extras', a.addons.map((x) => '${x.name} (+${formatCop(x.price)})').join(', ')),
          if (a.customExtras.isNotEmpty)
            _DetailRow(AI.tag, 'Extras libres', a.customExtras.map((x) => '${x.desc} (+${formatCop(x.price)})').join(', ')),
          _DetailRow(AI.user, 'Profesional', a.staffName),
          _DetailRow(AI.clock, 'Duración', formatDuration(a.minutes)),
          _DetailRow(AI.cash, 'Total', formatCop(a.total)),
          if (a.paymentMethod != null) _DetailRow(AI.card, 'Pago', paymentMethods[a.paymentMethod] ?? a.paymentMethod!),
          if (a.notes.isNotEmpty) _DetailRow(AI.edit, 'Notas', a.notes),
          if (a.status.isOpen) _DetailRow(AI.bell, 'Recordatorio', reminderStatus(a).$1),
        ]),
      ).reveal(2),
      const SizedBox(height: 20),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (a.status == ApptStatus.pendiente)
          AureaButton.gold(icon: AI.check, label: 'Confirmar reserva', onPressed: () => act(() => repo.confirm(a), 'Reserva de $first confirmada.')),
        if (a.status == ApptStatus.confirmada)
          AureaButton.gold(icon: AI.cash, label: 'Completar y cobrar', onPressed: () => then(() => openCheckout(hostContext, ref, a))),
        if (a.status.isOpen) ...[
          AureaButton(icon: AI.repeat, label: 'Reprogramar', onPressed: () => then(() => openReschedule(hostContext, ref, a))),
          AureaButton(icon: AI.chat, label: 'Recordar por WhatsApp', onPressed: () async {
            await openWhatsApp(a.clientPhone, reminder);
            await repo.markWhatsAppReminded(a.id);
          }),
          if (a.start.isBefore(DateTime.now()))
            AureaButton(
              icon: AI.ban,
              label: 'No asistió',
              onPressed: () => act(() => repo.markNoShow(a), 'Marcada como inasistencia.', tone: Tone.warn),
            ),
          AureaButton(
            icon: AI.close,
            label: 'Cancelar cita',
            foreground: c.bad,
            onPressed: () async {
              final ok = await confirmDialog(context,
                  title: 'Cancelar la cita',
                  message: 'Se libera el horario de las ${formatHour(a.start)} con ${a.staffName}.',
                  confirmLabel: 'Sí, cancelar',
                  danger: true);
              if (ok) await act(() => repo.cancel(a), 'Cita cancelada. El horario quedó libre.', tone: Tone.info);
            },
          ),
        ],
        if (a.status == ApptStatus.completada)
          AureaButton(
            icon: AI.chat,
            label: 'Agradecer por WhatsApp',
            onPressed: () => openWhatsApp(a.clientPhone, 'Gracias por tu visita, $first. ¡Te esperamos en ${biz?.name ?? 'nuestro negocio'}!'),
          ),
      ]).reveal(3),
    ]);
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.icon, this.label, this.value);
  final AI icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
      AIcon(icon, size: 16, color: c.gold),
      SizedBox(width: 104, child: Text(label, style: TextStyle(color: c.muted, fontSize: 13.5))),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontFeatures: AureaText.tabular))),
    ]);
  }
}

/// Atajo para pantallas que reciben ?appt=ID (paleta de comandos).
void openApptById(BuildContext context, WidgetRef ref, List<Appointment> list, String? id) {
  if (id == null) return;
  final a = list.where((x) => x.id == id).firstOrNull;
  if (a != null) openAppointmentDrawer(context, ref, a);
}

extension GoClient on BuildContext {
  void goClient(String id) => go('/panel/clientes?id=$id');
}
