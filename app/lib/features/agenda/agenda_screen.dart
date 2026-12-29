import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../data/models/models.dart';
import '../../data/repos/appointments_repo.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/session.dart';
import '../../domain/slots.dart';
import '../../shell/app_shell.dart';
import 'appointment_forms.dart';

enum _Mode { day, week }

const _slotH = 22.0; // alto de 15 minutos
const _hourH = _slotH * 4;
const _gutter = 76.0; // cabe «12:00 p. m.» sin cortarse

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key, this.openApptId});
  final String? openApptId;

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  _Mode _mode = _Mode.day;
  DateTime _day = bogotaMidnight(DateTime.now());
  String? _staffFilter; // null = todos
  bool _openedFromLink = false;

  DateTime get _weekStart => _day.subtract(Duration(days: weekdayIndex(_day)));

  void _shift(int dir) => setState(() => _day = bogotaMidnight(_day.add(Duration(days: (_mode == _Mode.day ? 1 : 7) * dir, hours: 3))));

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final bp = Bp.of(context);
    final member = ref.watch(membershipProvider).value;
    final staffAsync = ref.watch(staffProvider);
    final range = _mode == _Mode.day ? dayRangeOf(_day) : dayRangeOf(_weekStart, days: 7);
    final apptsAsync = ref.watch(appointmentsInRangeProvider(range));
    final today = dayKey(DateTime.now()) == dayKey(_day);

    // Abrir detalle si llegó ?appt=ID (paleta de comandos).
    if (!_openedFromLink && widget.openApptId != null && apptsAsync.hasValue) {
      _openedFromLink = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openApptById(context, ref, apptsAsync.value!, widget.openApptId);
      });
    }

    final title = _mode == _Mode.day
        ? formatLongDate(_day)
        : '${formatShortDate(_weekStart)} – ${formatShortDate(_weekStart.add(const Duration(days: 6, hours: 3)))}';

    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        // Barra de herramientas
        Wrap(
          spacing: 8,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
              AureaButton.icon(AI.chevleft, tooltip: 'Anterior', onPressed: () => _shift(-1)),
              AureaButton(label: 'Hoy', onPressed: today ? null : () => setState(() => _day = bogotaMidnight(DateTime.now()))),
              AureaButton.icon(AI.chev, tooltip: 'Siguiente', onPressed: () => _shift(1)),
              const SizedBox(width: 4),
              Flexible(
                child: AnimatedSwitcher(
                  duration: Motion.medium,
                  child: Text(title, key: ValueKey(title), style: context.at.d(bp.sm ? 26 : 21)),
                ),
              ),
            ]),
            Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
              SegmentedTabs<_Mode>(
                tabs: const [(_Mode.day, 'Día'), (_Mode.week, 'Semana')],
                value: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
              AureaButton.gold(
                icon: AI.plus,
                label: bp.sm ? 'Nueva cita' : null,
                tooltip: 'Nueva cita',
                onPressed: () => openNewAppointment(context, ref, day: _day),
              ),
            ]),
          ],
        ).reveal(0),
        // Filtro por profesional
        if (staffAsync.hasValue && staffAsync.value!.where((s) => s.active).length > 1)
          Wrap(spacing: 8, runSpacing: 8, children: [
            SelectTile(dense: true, label: 'Todo el equipo', selected: _staffFilter == null, onTap: () => setState(() => _staffFilter = null)),
            for (final s in staffAsync.value!.where((s) => s.active))
              SelectTile(
                dense: true,
                label: s.name,
                selected: _staffFilter == s.id,
                onTap: () => setState(() => _staffFilter = s.id),
              ),
            if (member != null && !member.isOwner && member.staffId != null)
              SelectTile(dense: true, icon: AI.user, label: 'Solo mías', selected: _staffFilter == member.staffId, onTap: () => setState(() => _staffFilter = member.staffId)),
          ]).reveal(1),
        AsyncValueView<List<Appointment>>(
          value: apptsAsync,
          onRetry: () => ref.invalidate(appointmentsInRangeProvider(range)),
          data: (appts) {
            final staff = (staffAsync.value ?? const []).where((s) => s.active && (_staffFilter == null || s.id == _staffFilter)).toList();
            final visible = appts.where((a) => _staffFilter == null || a.staffId == _staffFilter).toList();
            if (staff.isEmpty) {
              return const EmptyView(icon: AI.users, title: 'No hay profesionales activos', message: 'Agrega tu equipo en Equipo y horarios.');
            }
            return AnimatedSwitcher(
              duration: Motion.long,
              switchInCurve: Motion.gem,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, .015), end: Offset.zero).animate(a), child: child),
              ),
              child: _mode == _Mode.day
                  ? _DayView(key: ValueKey('d${dayKey(_day)}$_staffFilter'), day: _day, staff: staff, appts: visible)
                  : _WeekView(
                      key: ValueKey('w${dayKey(_weekStart)}$_staffFilter'),
                      weekStart: _weekStart,
                      appts: visible,
                      onDay: (d) => setState(() {
                        _day = d;
                        _mode = _Mode.day;
                      }),
                    ),
            );
          },
        ).reveal(2),
        // Leyenda
        Wrap(spacing: 12, runSpacing: 8, children: [
          for (final s in ApptStatus.values) StatusChip(s.label, tone: statusTone(s)),
          Text('Toca un espacio libre para agendar ahí.', style: TextStyle(fontSize: 12, color: c.muted)),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ DÍA

class _DayView extends ConsumerStatefulWidget {
  const _DayView({super.key, required this.day, required this.staff, required this.appts});
  final DateTime day;
  final List<StaffMember> staff;
  final List<Appointment> appts;

  @override
  ConsumerState<_DayView> createState() => _DayViewState();
}

class _DayViewState extends ConsumerState<_DayView> {
  Timer? _tick;
  final _hScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final dk = dayKey(widget.day);
    final exceptions = ref.watch(exceptionsProvider).value ?? const [];
    final blocksBy = {for (final s in widget.staff) s.id: blocksForDay(s, dk, exceptions)};
    final allBlocks = blocksBy.values.expand((b) => b).toList();
    final apptMinutes = widget.appts.map((a) => (minuteOfDay(a.start), minuteOfDay(a.start) + a.minutes));
    var from = allBlocks.isEmpty ? 8 * 60 : allBlocks.map((b) => b.start).reduce((a, b) => a < b ? a : b);
    var to = allBlocks.isEmpty ? 19 * 60 : allBlocks.map((b) => b.end).reduce((a, b) => a > b ? a : b);
    for (final (s, e) in apptMinutes) {
      if (s < from) from = s;
      if (e > to) to = e;
    }
    from = (from ~/ 60) * 60;
    to = ((to + 59) ~/ 60) * 60;
    final hours = (to - from) ~/ 60;
    final height = hours * _hourH;
    final now = DateTime.now();
    final nowMin = dayKey(now) == dk ? minuteOfDay(now) : null;
    final closed = exceptions.where((e) => e.date == dk && e.staffId == null && e.closed).firstOrNull;

    double y(int minute) => (minute - from) / 60 * _hourH;

    return LayoutBuilder(builder: (context, box) {
      // Las columnas llenan la tarjeta (menos su borde de 1 px por lado); con muchas, hay scroll.
      final colW = math.max(200.0, (box.maxWidth - 2 - _gutter) / widget.staff.length);
      final gridW = _gutter + colW * widget.staff.length;

      Widget column(StaffMember s) {
        final blocks = blocksBy[s.id]!;
        final mine = widget.appts.where((a) => a.staffId == s.id).toList();
        return SizedBox(
          width: colW,
          height: height,
          child: Stack(children: [
            // fondo: fuera de horario rayado tenue
            Positioned.fill(child: ColoredBox(color: c.surface2.withValues(alpha: .6))),
            for (final b in blocks)
              Positioned(
                top: y(b.start),
                height: y(b.end) - y(b.start),
                left: 0,
                right: 0,
                child: _FreeArea(
                  onTapMinute: (offsetY) {
                    final m = from + (offsetY / _hourH * 60).floor() ~/ 15 * 15;
                    openNewAppointment(context, ref, day: widget.day, staffId: s.id, startMinute: m);
                  },
                  top: y(b.start),
                ),
              ),
            // líneas de hora
            for (var h = 0; h <= hours; h++)
              Positioned(top: h * _hourH, left: 0, right: 0, child: Container(height: 1, color: c.line)),
            for (var h = 0; h < hours; h++)
              Positioned(
                top: h * _hourH + _hourH / 2,
                left: 0,
                right: 0,
                child: Container(height: 1, color: c.line.withValues(alpha: c.line.a * .45)),
              ),
            Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 1, color: c.line)),
            // citas
            for (final (i, a) in mine.indexed)
              Positioned(
                top: y(minuteOfDay(a.start)) + 1,
                height: (a.minutes / 60 * _hourH - 2).clamp(20.0, double.infinity),
                left: 4,
                right: 4,
                child: _ApptBlock(appt: a, onTap: () => openAppointmentDrawer(context, ref, a)).reveal(i),
              ),
          ]),
        );
      }

      final grid = SizedBox(
        width: gridW,
        child: Column(children: [
          // cabecera por profesional
          Row(children: [
            const SizedBox(width: _gutter),
            for (final s in widget.staff)
              SizedBox(
                width: colW,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(spacing: 10, children: [
                    PersonAvatar(s.name, photo: s.photo, size: 34),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          blocksBy[s.id]!.isEmpty
                              ? 'No atiende'
                              : blocksBy[s.id]!.map((b) => '${TimeBlock.fmt(b.start)}–${TimeBlock.fmt(b.end)}').join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: c.muted, fontFeatures: AureaText.tabular),
                        ),
                      ]),
                    ),
                    StatusChip('${widget.appts.where((a) => a.staffId == s.id && a.status != ApptStatus.cancelada).length}', dot: false),
                  ]),
                ),
              ),
          ]),
          Divider(height: 1, color: c.line),
          SizedBox(
            height: height + 12,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                top: 6,
                left: 0,
                right: 0,
                bottom: 6,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: _gutter,
                    height: height,
                    child: Stack(clipBehavior: Clip.none, children: [
                      for (var h = 0; h <= hours; h++)
                        Positioned(
                          top: h * _hourH - 7,
                          right: 8,
                          child: Text(
                            formatHour(widget.day.add(Duration(minutes: from + h * 60))),
                            style: TextStyle(fontSize: 11, color: c.muted, fontFeatures: AureaText.tabular),
                          ),
                        ),
                    ]),
                  ),
                  for (final s in widget.staff) column(s),
                ]),
              ),
              // línea de "ahora"
              if (nowMin != null && nowMin >= from && nowMin <= to)
                Positioned(
                  top: 6 + y(nowMin) - 5,
                  left: _gutter - 6,
                  right: 0,
                  child: IgnorePointer(
                    child: Row(children: [
                      LiveDot(color: c.rose),
                      Expanded(child: Container(height: 2, color: c.rose)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      );

      return AureaCard(
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (closed != null)
            Container(
              padding: const EdgeInsets.all(12),
              color: c.warnBg,
              child: Text('Negocio cerrado: ${closed.label.isEmpty ? 'día no laborable' : closed.label}',
                  style: TextStyle(color: c.warn, fontWeight: FontWeight.w600)),
            ),
          Scrollbar(
            controller: _hScroll,
            child: SingleChildScrollView(controller: _hScroll, scrollDirection: Axis.horizontal, child: grid),
          ),
        ]),
      );
    });
  }
}

class _FreeArea extends StatefulWidget {
  const _FreeArea({required this.onTapMinute, required this.top});
  final void Function(double offsetY) onTapMinute;
  final double top;

  @override
  State<_FreeArea> createState() => _FreeAreaState();
}

class _FreeAreaState extends State<_FreeArea> {
  double? _hoverY;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onHover: (e) => setState(() => _hoverY = (e.localPosition.dy ~/ _slotH) * _slotH),
      onExit: (_) => setState(() => _hoverY = null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => widget.onTapMinute(widget.top + d.localPosition.dy),
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: c.surface)),
          if (_hoverY != null)
            Positioned(
              top: _hoverY,
              left: 4,
              right: 4,
              height: _slotH,
              child: Container(
                decoration: BoxDecoration(
                  color: c.gold1.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: c.gold1.withValues(alpha: .5)),
                ),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 8),
                child: Text('+ Agendar', style: TextStyle(fontSize: 11, color: c.gold, fontWeight: FontWeight.w600)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _ApptBlock extends StatefulWidget {
  const _ApptBlock({required this.appt, required this.onTap});
  final Appointment appt;
  final VoidCallback onTap;

  @override
  State<_ApptBlock> createState() => _ApptBlockState();
}

class _ApptBlockState extends State<_ApptBlock> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final a = widget.appt;
    final tone = statusTone(a.status);
    final color = c.toneColor(tone);
    final faded = a.status == ApptStatus.cancelada || a.status == ApptStatus.noAsistio;
    return Semantics(
      button: true,
      label: '${formatHour(a.start)} ${a.clientName}, ${a.servicesLabel}, ${a.status.label}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            curve: Motion.gem,
            transform: Matrix4.translationValues(0, _hover ? -1 : 0, 0),
            padding: const EdgeInsets.fromLTRB(10, 4, 8, 4),
            decoration: BoxDecoration(
              // En claro el bloque es neutro: el estado lo dan la barra y la hora, sin teñir el fondo.
              color: (c.isDark ? Color.alphaBlend(c.toneBg(tone), c.surface) : c.surface2).withValues(alpha: faded ? .55 : 1),
              borderRadius: BorderRadius.circular(10),
              border: Border(left: BorderSide(color: color, width: 3)),
              boxShadow: _hover ? c.shadow2 : c.shadow1,
            ),
            child: LayoutBuilder(builder: (context, box) {
              final tall = box.maxHeight > 44;
              return Opacity(
                opacity: faded ? .65 : 1,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Text(formatHour(a.start), style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700, fontFeatures: AureaText.tabular)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        a.clientName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                          decoration: faded ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (a.source == 'online') AIcon(AI.link, size: 12, color: c.muted),
                  ]),
                  if (tall)
                    Flexible(
                      child: Text(
                        '${a.servicesLabel}${a.addons.isNotEmpty ? ' + ${a.addons.length} extra' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.ink2),
                      ),
                    ),
                ]),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ SEMANA

class _WeekView extends ConsumerWidget {
  const _WeekView({super.key, required this.weekStart, required this.appts, required this.onDay});
  final DateTime weekStart;
  final List<Appointment> appts;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final todayKey = dayKey(DateTime.now());
    final days = [for (var i = 0; i < 7; i++) bogotaMidnight(weekStart.add(Duration(days: i, hours: 3)))];
    const gap = 12.0;

    Widget grid(int cols, double cardW) {
      final narrow = cardW < 190;
      final cards = <Widget>[
        for (final (i, d) in days.indexed)
          Builder(builder: (context) {
            final list = appts.where((a) => dayKey(a.start) == dayKey(d)).toList();
            final active = list.where((a) => a.status != ApptStatus.cancelada).toList();
            final income = list.where((a) => a.status == ApptStatus.completada).fold<int>(0, (t, a) => t + (a.paidAmount ?? a.total));
            final isToday = dayKey(d) == todayKey;
            return AureaCard(
              padding: const EdgeInsets.all(14),
              onTap: () => onDay(d),
              borderColor: isToday ? c.gold1 : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Eyebrow(formatWeekdayShort(d), color: isToday ? c.gold : c.muted),
                      Text('${toBogota(d).day}', style: context.at.d(32, height: 1.1)),
                    ]),
                  ),
                  if (isToday) const StatusChip('Hoy', tone: Tone.gold),
                ]),
                const SizedBox(height: 8),
                Text('${active.length} ${active.length == 1 ? 'cita' : 'citas'}${income > 0 ? ' · ${formatCop(income)}' : ''}',
                    style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 8),
                for (final a in active.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Container(width: 6, height: 6, decoration: BoxDecoration(color: c.toneColor(statusTone(a.status)), shape: BoxShape.circle)),
                      ),
                      Expanded(
                        // En columnas angostas el nombre va debajo de la hora.
                        child: Flex(
                          direction: narrow ? Axis.vertical : Axis.horizontal,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: narrow ? 0 : 6,
                          children: [
                            Text(formatHour(a.start), style: const TextStyle(fontSize: 12, fontFeatures: AureaText.tabular)),
                            Flexible(
                              fit: FlexFit.loose,
                              child: Text(a.clientName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.ink2)),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                if (active.length > 5) Text('+${active.length - 5} más', style: TextStyle(fontSize: 12, color: c.gold)),
                if (active.isEmpty) Text('Libre', style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ).reveal(i);
          }),
      ];

      return Column(spacing: gap, children: [
        for (var r = 0; r < cards.length; r += cols)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [
              for (var i = r; i < r + cols; i++) Expanded(child: i < cards.length ? cards[i] : const SizedBox()),
            ]),
          ),
      ]);
    }

    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final cols = w >= 980 ? 7 : (w >= 700 ? 4 : (w >= 480 ? 2 : 1));
      return grid(cols, (w - gap * (cols - 1)) / cols);
    });
  }
}
