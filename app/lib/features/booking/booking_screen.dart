import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand.dart';
import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart' show SlotTaken;
import '../../domain/slots.dart';
import 'booking_repo.dart';

/// Días hacia adelante que se pueden reservar.
const _daysAhead = 14;

/// Margen mínimo entre ahora y la primera hora de hoy.
const _leadMinutes = 30;

/// /b/:slug: reserva pública en una sola página.
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _serviceIds = <String>{};
  String? _staffId;
  String? _dateKey;
  int? _minute;
  bool _saving = false;
  String? _error;

  /// Resumen de la reserva ya enviada.
  String? _done;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Widget _page(List<Widget> children) => Scaffold(
        backgroundColor: Colors.transparent,
        body: AureaBackground(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _notice(String title, String message, [AI icon = AI.store]) =>
      _page([EmptyView(icon: icon, title: title, message: message)]);

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(bookingBusinessProvider(widget.slug));
    return switch (business) {
      AsyncData(value: null) => _notice('No encontramos este negocio', 'Revisa que el link esté completo.'),
      AsyncData(value: final biz?) when biz.blocked() =>
        _notice(biz.name, 'Por ahora no está recibiendo reservas en línea.', AI.clock),
      AsyncData(value: final biz?) => _booking(context, biz),
      AsyncError(:final error) =>
        _page([ErrorView(error: error, onRetry: () => ref.invalidate(bookingBusinessProvider(widget.slug)))]),
      _ => _page(const [LoadingView()]),
    };
  }

  Widget _booking(BuildContext context, Business biz) {
    final c = context.au;
    final catalog = ref.watch(bookingCatalogProvider(biz.id));
    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Eyebrow('Reserva en línea'),
      Text(biz.name, style: context.at.d(40, height: 1.1)),
      if (biz.address != null) Text(biz.address!, style: TextStyle(color: c.muted)),
    ]);

    if (_done case final summary?) {
      return _page([
        header,
        EmptyView(icon: AI.check, title: '¡Solicitud enviada!', message: '$summary\nEl negocio te confirmará por WhatsApp.'),
      ]);
    }

    return switch (catalog) {
      AsyncData(:final value) when value.services.isEmpty || value.staff.isEmpty =>
        _notice(biz.name, 'Todavía no ha publicado sus servicios y horarios.', AI.clock),
      AsyncData(:final value) => _page([header, ..._steps(context, biz, value)]),
      AsyncError(:final error) =>
        _page([header, ErrorView(error: error, onRetry: () => ref.invalidate(bookingCatalogProvider(biz.id)))]),
      _ => _page([header, const LoadingView()]),
    };
  }

  List<Widget> _steps(BuildContext context, Business biz, BookingCatalog catalog) {
    final c = context.au;
    final muted = TextStyle(color: c.muted);
    final services = catalog.services.where((s) => _serviceIds.contains(s.id)).toList();
    final duration = services.fold<int>(0, (t, s) => t + s.duration);
    final total = services.fold<int>(0, (t, s) => t + s.price);
    final eligible = catalog.staff.where((m) => _serviceIds.every(m.serviceIds.contains)).toList();
    final staff = eligible.where((m) => m.id == _staffId).firstOrNull ?? (eligible.length == 1 ? eligible.first : null);

    final now = DateTime.now();
    final days = [for (var i = 0; i < _daysAhead; i++) bogotaMidnight(now).add(Duration(days: i))];
    // Solo los días en que atiende el profesional; por defecto, el primero.
    final openDays = staff == null
        ? const <String>[]
        : [for (final d in days) if (blocksForDay(staff, dayKey(d), catalog.exceptions).isNotEmpty) dayKey(d)];
    final dateKey = openDays.contains(_dateKey) ? _dateKey! : openDays.firstOrNull ?? dayKey(days.first);

    Widget times() {
      final busy = ref.watch(bookingBusyProvider((biz.id, dateKey)));
      return AsyncValueView<List<BusyRange>>(
        value: busy,
        loading: const LoadingView(compact: true),
        onRetry: () => ref.invalidate(bookingBusyProvider((biz.id, dateKey))),
        data: (ranges) {
          final starts = freeStarts(
            blocks: blocksForDay(staff!, dateKey, catalog.exceptions),
            busy: ranges,
            staffId: staff.id,
            duration: duration,
            notBefore: dateKey == dayKey(now) ? minuteOfDay(now) + _leadMinutes : null,
          );
          if (starts.isEmpty) return Text('No quedan horas este día. Prueba con otro.', style: muted);
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in starts)
              SelectTile(
                dense: true,
                label: formatHour(parseDayKey(dateKey).add(Duration(minutes: m))),
                selected: _minute == m,
                onTap: () => setState(() => _minute = m),
              ),
          ]);
        },
      );
    }

    // La hora elegida solo vale mientras siga libre.
    final busyNow = staff == null ? null : ref.watch(bookingBusyProvider((biz.id, dateKey))).value;
    final minute = _minute != null &&
            staff != null &&
            busyNow != null &&
            freeStarts(blocks: blocksForDay(staff, dateKey, catalog.exceptions), busy: busyNow, staffId: staff.id, duration: duration)
                .contains(_minute)
        ? _minute
        : null;

    return [
      _Step(
        title: '1. Elige el servicio',
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in catalog.services)
            SelectTile(
              label: s.name,
              subtitle: '${formatCop(s.price)} · ${formatDuration(s.duration)}',
              selected: _serviceIds.contains(s.id),
              onTap: () => setState(() {
                _serviceIds.contains(s.id) ? _serviceIds.remove(s.id) : _serviceIds.add(s.id);
                _minute = null;
              }),
            ),
        ]),
      ),
      if (services.isNotEmpty)
        _Step(
          title: '2. ¿Con quién?',
          child: eligible.isEmpty
              ? Text('Nadie hace todos esos servicios juntos. Elige menos o reserva por separado.', style: muted)
              : Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in eligible)
                    SelectTile(
                      label: m.name,
                      subtitle: m.role,
                      selected: staff?.id == m.id,
                      onTap: () => setState(() {
                        _staffId = m.id;
                        _minute = null;
                      }),
                    ),
                ]),
        ),
      if (services.isNotEmpty && staff != null)
        _Step(
          title: '3. Día y hora',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final key in openDays)
                SelectTile(
                  dense: true,
                  label: formatWeekdayShort(parseDayKey(key)),
                  selected: key == dateKey,
                  onTap: () => setState(() {
                    _dateKey = key;
                    _minute = null;
                  }),
                ),
            ]),
            times(),
          ]),
        ),
      if (services.isNotEmpty && staff != null && minute != null)
        _Step(
          title: '4. Tus datos',
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              Text(
                '${formatDayTitle(parseDayKey(dateKey))}, ${formatHour(parseDayKey(dateKey).add(Duration(minutes: minute)))} · ${formatCop(total)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              GlowTextField(
                label: 'Tu nombre',
                icon: AI.user,
                controller: _name,
                autofillHints: const [AutofillHints.name],
                validator: (v) => v.trim().length < 2 || v.trim().length >= 80 ? 'Escribe tu nombre' : null,
              ),
              GlowTextField(
                label: 'Tu celular (WhatsApp)',
                icon: AI.chat,
                prefixText: '+57 ',
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: const [ColombianPhoneFormatter()],
                validator: Validators.phone,
              ),
              if (_error != null) Text(_error!, style: TextStyle(color: c.bad)),
              AureaButton.gold(
                label: 'Reservar',
                loading: _saving,
                expand: true,
                onPressed: () => _submit(biz, staff, services, parseDayKey(dateKey).add(Duration(minutes: minute))),
              ),
            ]),
          ),
        ),
      Text('Reservas con ${Brand.name}', textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
    ];
  }

  Future<void> _submit(Business biz, StaffMember staff, List<Service> services, DateTime start) async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await createOnlineBooking(
        bizId: biz.id,
        staff: staff,
        services: services,
        start: start,
        clientName: _name.text.trim(),
        clientPhone: normalizeColombianMobile(_phone.text)!,
      );
      if (!mounted) return;
      setState(() => _done = '${formatDayTitle(start)}, ${formatHour(start)} con ${staff.firstName}.');
    } on SlotTaken catch (e) {
      if (mounted) {
        setState(() {
          _minute = null;
          _error = '$e';
        });
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'permission-denied'
            ? 'No pudimos reservar. Si acabas de hacer otra reserva, espera 2 minutos.'
            : 'No pudimos reservar. Revisa tu conexión e inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AureaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Text(title, style: context.at.d(24, height: 1.1)),
          child,
        ]),
      );
}
