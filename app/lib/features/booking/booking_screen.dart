import 'package:animations/animations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand.dart';
import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/pwa/pwa.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/step_progress.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart' show SlotTaken;
import '../../domain/checkout.dart';
import '../../domain/slots.dart';
import '../auth/auth_providers.dart';
import 'app_cards.dart';
import 'booking_calendar.dart';
import 'booking_repo.dart';
import 'notification_prompt.dart';
import 'public_page.dart';
import 'visitor.dart';

/// Días hacia adelante que se pueden reservar.
const _daysAhead = 14;

/// Margen mínimo entre ahora y la primera hora de hoy.
const _leadMinutes = 30;

const _stepLabels = ['Servicio', 'Profesional', 'Fecha', 'Datos'];
const _stepTitles = ['¿Qué te vas a hacer?', '¿Con quién?', 'Elige día y hora', 'Tus datos'];

/// /n/:slug/reservar: reserva pública por pasos.
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  final _scroll = ScrollController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _serviceIds = <String>{};
  final _addonIds = <String>{};
  int _step = 0;
  bool _reverse = false;
  String? _staffId;
  String? _dateKey;
  int? _minute;
  bool _saving = false;
  String? _error;

  /// Resumen de la reserva ya enviada.
  String? _done;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prefill(ref.read(visitorProfileProvider).value);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _page(List<Widget> children, {Widget? bottom}) => PublicPage(controller: _scroll, bottom: bottom, children: children);

  Widget _notice(String title, String message, [AI icon = AI.store]) =>
      _page([EmptyView(icon: icon, title: title, message: message)]);

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(bookingBusinessProvider(widget.slug));
    return switch (business) {
      AsyncData(value: null) => _notice('No encontramos este negocio', 'Revisa que el link esté completo.'),
      AsyncData(value: final biz?) when biz.blocked() =>
        _notice(biz.name, 'Por ahora no está recibiendo reservas en línea.', AI.clock),
      AsyncData(value: final biz?) => Title(title: biz.name, color: context.au.gold, child: _booking(context, biz)),
      AsyncError(:final error) =>
        _page([ErrorView(error: error, onRetry: () => ref.invalidate(bookingBusinessProvider(widget.slug)))]),
      _ => _page(const [LoadingView()]),
    };
  }

  Widget _booking(BuildContext context, Business biz) {
    final catalog = ref.watch(bookingCatalogProvider(biz.id));
    final header = BusinessHeader(biz, eyebrow: 'Reserva en línea');
    // Prellena lo guardado (o el nombre de Google) sin pisar lo que ya escribió.
    ref.listen(visitorProfileProvider, (_, next) => _prefill(next.value));
    ref.listen(visitorProvider, (_, next) => _prefill(ref.read(visitorProfileProvider).value));
    final myAppointments = AureaButton(label: 'Ver mis citas', expand: true, onPressed: () => context.go('/n/${widget.slug}/mis-citas'));

    if (_done case final summary?) {
      return _page([
        header,
        AureaCard(
          padding: const EdgeInsets.all(28),
          child: Column(spacing: 12, children: [
            const Sparkle(child: GoldBadge(size: 64, radius: 32, icon: AI.check)),
            GoldText('¡Solicitud enviada!', shimmer: true, style: context.at.d(38, weight: FontWeight.w600)),
            Text(summary, textAlign: TextAlign.center, style: context.at.d(24, height: 1.2)),
            Text('El negocio te confirmará por WhatsApp.', textAlign: TextAlign.center, style: TextStyle(color: context.au.muted)),
          ]),
        ).pop(),
        BusinessAppCard(business: biz),
        myAppointments,
      ]);
    }

    return switch (catalog) {
      AsyncData(:final value) when value.services.isEmpty || value.staff.isEmpty =>
        _notice(biz.name, 'Todavía no ha publicado sus servicios y horarios.', AI.clock),
      AsyncData(:final value) => _wizard(context, biz, value, header, myAppointments),
      AsyncError(:final error) =>
        _page([header, ErrorView(error: error, onRetry: () => ref.invalidate(bookingCatalogProvider(biz.id)))]),
      _ => _page([header, const LoadingView()]),
    };
  }

  Widget _wizard(BuildContext context, Business biz, BookingCatalog catalog, Widget header, Widget myAppointments) {
    final (:body, :bar) = _steps(context, biz, catalog);
    return _page([
      header,
      if (canInstallApp)
        Align(
          alignment: Alignment.centerLeft,
          child: AureaButton(
            small: true,
            icon: AI.plus,
            label: 'Instalar app',
            onPressed: () async {
              await installApp();
              if (mounted) setState(() {});
            },
          ),
        ),
      ...body,
      if (ref.watch(visitorProvider).value != null) myAppointments,
      Text('Reservas con ${Brand.name} · ${Brand.by}', textAlign: TextAlign.center, style: TextStyle(color: context.au.muted, fontSize: 12)),
    ], bottom: bar);
  }

  void _prefill(({String? name, String? phone})? profile) {
    final name = profile?.name ?? ref.read(visitorProvider).value?.name;
    if (_name.text.isEmpty && name != null && name.isNotEmpty) _name.text = name;
    final phone = profile?.phone;
    if (_phone.text.isEmpty && phone != null) {
      _phone.text = const ColombianPhoneFormatter()
          .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: phone.replaceFirst('+57', '')))
          .text;
    }
  }

  Future<void> _forget() async {
    await FirebaseAuth.instance.signOut();
    _name.clear();
    _phone.clear();
  }

  void _go(int step) {
    setState(() {
      _reverse = step < _step;
      _step = step;
    });
    if (_scroll.hasClients) _scroll.animateTo(0, duration: Motion.medium, curve: Motion.gem);
  }

  /// Opciones grandes: dos columnas si caben, una en el celular.
  Widget _grid(List<Widget> tiles) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth >= 520 ? (box.maxWidth - 12) / 2 : box.maxWidth;
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final t in tiles) SizedBox(width: width, child: t)]);
      });

  /// Horas en bloques: mañana, tarde y noche.
  Widget _times(List<int> free, DateTime day) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        for (final (label, from, to) in const [('Mañana', 0, 720), ('Tarde', 720, 1080), ('Noche', 1080, 1440)])
          if (free.any((m) => m >= from && m < to)) ...[
            Text(label.toUpperCase(), style: context.at.label),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final m in free.where((m) => m >= from && m < to))
                SelectTile(
                  label: formatHour(day.add(Duration(minutes: m))),
                  selected: _minute == m,
                  onTap: () => setState(() {
                    _minute = m;
                    _error = null;
                  }),
                ),
            ]),
          ],
      ]);

  ({List<Widget> body, Widget bar}) _steps(BuildContext context, Business biz, BookingCatalog catalog) {
    final c = context.au;
    final muted = TextStyle(color: c.muted, fontSize: 16);
    final services = catalog.services.where((s) => _serviceIds.contains(s.id)).toList();
    final addons = [
      for (final a in catalog.addons)
        if (_addonIds.contains(a.id)) AddonLine.fromMap(a.toLine()),
    ];
    final duration = totalDuration(services, addons);
    final total = computeTotals(services: services, addons: addons, custom: const []).total;
    final eligible = catalog.staff.where((m) => _serviceIds.every(m.serviceIds.contains)).toList();
    final staff = eligible.where((m) => m.id == _staffId).firstOrNull ?? (eligible.length == 1 ? eligible.first : null);

    final now = DateTime.now();
    final days = [for (var i = 0; i < _daysAhead; i++) bogotaMidnight(now).add(Duration(days: i))];
    List<int> starts(String key, List<BusyRange> busy) => freeStarts(
          blocks: blocksForDay(staff!, key, catalog.exceptions),
          busy: busy,
          staffId: staff.id,
          duration: duration,
          notBefore: key == dayKey(now) ? minuteOfDay(now) + _leadMinutes : null,
        );
    // Solo los días en que la cita cabe en el horario; por defecto, el primero.
    final openDays = staff == null
        ? const <String>[]
        : [
            for (final d in days)
              if (starts(dayKey(d), const []).isNotEmpty) dayKey(d),
          ];
    final dateKey = openDays.contains(_dateKey) ? _dateKey! : openDays.firstOrNull ?? dayKey(days.first);

    // La hora elegida solo vale mientras siga libre.
    final busy = staff == null ? null : ref.watch(bookingBusyProvider((biz.id, dateKey)));
    final ranges = busy?.value;
    final minute = ranges != null && _minute != null && starts(dateKey, ranges).contains(_minute) ? _minute : null;
    final startAt = minute == null ? null : parseDayKey(dateKey).add(Duration(minutes: minute));

    // Hasta dónde se puede estar según lo elegido.
    final reachable = services.isEmpty
        ? 0
        : staff == null
            ? 1
            : minute == null
                ? 2
                : 3;
    final step = _step < reachable ? _step : reachable;

    Widget servicesStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          _grid([
            for (final s in catalog.services)
              SelectTile(
                large: true,
                label: s.name,
                subtitle: '${formatCop(s.price)} · ${formatDuration(s.duration)}'
                    '${s.description.isEmpty ? '' : '\n${s.description}'}',
                leading: s.photo?.isNotEmpty ?? false
                    ? SizedBox.square(dimension: 68, child: TintedPhoto(s.photo!, radius: 12, zoomOnHover: false))
                    : null,
                selected: _serviceIds.contains(s.id),
                onTap: () => setState(() {
                  _serviceIds.contains(s.id) ? _serviceIds.remove(s.id) : _serviceIds.add(s.id);
                  if (_serviceIds.isEmpty) _addonIds.clear();
                  _minute = null;
                }),
              ),
          ]),
          // Los adicionales se despliegan al elegir el primer servicio.
          AnimatedSize(
            duration: context.reduceMotion ? Duration.zero : Motion.long,
            curve: Motion.gem,
            alignment: Alignment.topCenter,
            child: services.isEmpty || catalog.addons.isEmpty
                ? const SizedBox(width: double.infinity)
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    Text('Adicionales (opcional)', style: context.at.d(26, height: 1.1)),
                    _grid([
                      for (final a in catalog.addons)
                        SelectTile(
                          large: true,
                          label: a.name,
                          subtitle: '+${formatCop(a.price)}${a.extraMinutes > 0 ? ' · +${formatDuration(a.extraMinutes)}' : ''}',
                          selected: _addonIds.contains(a.id),
                          onTap: () => setState(() {
                            _addonIds.contains(a.id) ? _addonIds.remove(a.id) : _addonIds.add(a.id);
                            _minute = null;
                          }),
                        ),
                    ]),
                  ]).pop(),
          ),
        ]);

    Widget staffStep() => eligible.isEmpty
        ? Text('Nadie hace todos esos servicios juntos. Elige menos o reserva por separado.', style: muted)
        : _grid([
            for (final m in eligible)
              SelectTile(
                large: true,
                label: m.name,
                subtitle: m.role,
                leading: PersonAvatar(m.name, photo: m.photo, size: 56),
                selected: staff?.id == m.id,
                onTap: () => setState(() {
                  _staffId = m.id;
                  _minute = null;
                }),
              ),
          ]);

    Widget dateStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          BookingCalendar(
            days: days,
            openKeys: openDays.toSet(),
            selected: openDays.isEmpty ? null : dateKey,
            onSelect: (key) => setState(() {
              _dateKey = key;
              _minute = null;
            }),
          ),
          if (openDays.isEmpty)
            Text('No hay días disponibles en las próximas dos semanas.', style: muted)
          else ...[
            Text(formatDayTitle(parseDayKey(dateKey)), style: context.at.d(26, height: 1.1)),
            if (_error != null) Text(_error!, style: TextStyle(color: c.bad)),
            AsyncValueView<List<BusyRange>>(
              value: busy!,
              loading: const LoadingView(compact: true),
              onRetry: () => ref.invalidate(bookingBusyProvider((biz.id, dateKey))),
              data: (ranges) {
                final free = starts(dateKey, ranges);
                if (free.isEmpty) return Text('No quedan horas este día. Prueba con otro.', style: muted);
                return _times(free, parseDayKey(dateKey));
              },
            ),
          ],
        ]);

    // Sin GlobalKey: durante la transición pueden convivir dos copias del paso.
    final visitor = ref.watch(visitorProvider).value;

    Widget dataStep() => Form(
          child: Builder(
            builder: (form) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              Tile(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                  Text('${formatDayTitle(startAt!)}, ${formatHour(startAt)}', style: context.at.d(28, height: 1.1)),
                  Text('Con ${staff!.firstName}', style: muted),
                  Text([...services.map((s) => s.name), ...addons.map((a) => a.name)].join(' + '), style: muted),
                ]),
              ),
              if (visitor?.google ?? false)
                Text('Entraste como ${visitor!.email}', style: muted)
              else
                GoogleButton(onContinue: continueWithGoogle, errorMessage: authErrorMessage),
              if (visitor != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: _forget, child: const Text('No soy yo')),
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
                onPressed: () => _submit(Form.of(form), biz, staff, services, addons, startAt),
              ),
            ]),
          ),
        );

    final body = <Widget>[
      StepProgress(step: step, total: _stepLabels.length, labels: _stepLabels),
      AnimatedSize(
        duration: context.reduceMotion ? Duration.zero : Motion.medium,
        curve: Motion.gem,
        alignment: Alignment.topCenter,
        child: PageTransitionSwitcher(
          duration: context.reduceMotion ? Duration.zero : Motion.long,
          reverse: _reverse,
          layoutBuilder: (entries) => Stack(alignment: Alignment.topCenter, children: entries),
          transitionBuilder: (child, a, s) => SharedAxisTransition(
            animation: a,
            secondaryAnimation: s,
            transitionType: SharedAxisTransitionType.horizontal,
            fillColor: Colors.transparent,
            child: child,
          ),
          child: _Step(
            key: ValueKey(step),
            title: _stepTitles[step],
            child: switch (step) { 0 => servicesStep(), 1 => staffStep(), 2 => dateStep(), _ => dataStep() },
          ),
        ),
      ),
    ];
    final bar = Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
      Text(
        services.isEmpty ? 'Elige un servicio para empezar' : '${formatDuration(duration)} · ${formatCop(total)}',
        style: services.isEmpty ? muted : context.at.d(26, color: c.gold),
      ),
      Row(spacing: 12, children: [
        if (step > 0) Expanded(child: AureaButton(label: 'Atrás', expand: true, onPressed: () => _go(step - 1))),
        if (step < 3)
          Expanded(
            child: AureaButton.gold(
              label: 'Continuar',
              expand: true,
              onPressed: reachable > step ? () => _go(step + 1) : null,
            ),
          ),
      ]),
    ]);
    return (body: body, bar: bar);
  }

  Future<void> _submit(
    FormState form,
    Business biz,
    StaffMember staff,
    List<Service> services,
    List<AddonLine> addons,
    DateTime start,
  ) async {
    if (_saving || !form.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await createOnlineBooking(
        bizId: biz.id,
        staff: staff,
        services: services,
        addons: addons,
        start: start,
        clientName: _name.text.trim(),
        clientPhone: normalizeColombianMobile(_phone.text)!,
      );
      // La reserva ya quedó: si esto falla solo se vuelven a pedir los datos.
      saveVisitorProfile(name: _name.text.trim(), phone: normalizeColombianMobile(_phone.text)!).ignore();
      if (!mounted) return;
      setState(() => _done = '${formatDayTitle(start)}, ${formatHour(start)} con ${staff.firstName}.');
      // Deja ver la confirmación antes de invitar a activar los avisos.
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) await offerNotifications(context, ref, biz);
    } on SlotTaken catch (e) {
      if (mounted) {
        setState(() {
          _minute = null;
          _error = '$e';
        });
        _go(2);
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
  const _Step({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AureaCard(
        padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
          Text(title, style: context.at.d(34, height: 1.1)),
          child,
        ]),
      );
}
