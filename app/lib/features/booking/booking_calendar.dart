import 'package:flutter/material.dart';

import '../../core/format/dates.dart';
import '../../core/ui/ui.dart';

const _weekdayInitials = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];
const _gap = 6.0;

/// Calendario de la reserva: semanas completas que cubren [days] (el rango
/// reservable). Los días de [openKeys] se eligen con un toque y comparten el
/// brillo dorado de `.gold-shimmer`, que barre el calendario en diagonal.
class BookingCalendar extends StatefulWidget {
  const BookingCalendar({
    super.key,
    required this.days,
    required this.openKeys,
    required this.selected,
    required this.onSelect,
  });

  /// Días consecutivos (medianoche de Colombia) que se pueden reservar.
  final List<DateTime> days;
  final Set<String> openKeys;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  State<BookingCalendar> createState() => _BookingCalendarState();
}

class _BookingCalendarState extends State<BookingCalendar> with SingleTickerProviderStateMixin {
  late final _shine = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _shine.stop() : _shine.repeat();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  String get _title {
    final a = toBogota(widget.days.first), b = toBogota(widget.days.last);
    if (a.month == b.month) return '${monthName(a.month)} ${a.year}';
    final from = a.year == b.year ? monthName(a.month) : '${monthName(a.month)} ${a.year}';
    return '$from – ${monthName(b.month).toLowerCase()} ${b.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final lead = weekdayIndex(widget.days.first);
    final start = widget.days.first.subtract(Duration(days: lead));
    final count = ((lead + widget.days.length) / 7).ceil() * 7;
    final inRange = {for (final d in widget.days) dayKey(d)};

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: _gap, children: [
      Text(_title, textAlign: TextAlign.center, style: context.at.d(28, color: c.ink)),
      Row(spacing: _gap, children: [
        for (final d in _weekdayInitials)
          Expanded(child: Text(d.toUpperCase(), textAlign: TextAlign.center, style: context.at.label)),
      ]),
      LayoutBuilder(builder: (context, box) {
        final cellWidth = (box.maxWidth - _gap * 6) / 7;
        final cellHeight = (cellWidth * .9).clamp(58.0, 84.0);
        return Column(spacing: _gap, children: [
          for (var row = 0; row < count ~/ 7; row++)
            Row(spacing: _gap, children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: () {
                  final date = start.add(Duration(days: row * 7 + col));
                  final key = dayKey(date);
                  final local = toBogota(date);
                  return _DayCell(
                    key: ValueKey('day-$key'),
                    day: local.day,
                    height: cellHeight,
                    // Marca el cambio de mes dentro de la cuadrícula.
                    month: local.day == 1 ? monthName(local.month).substring(0, 3).toLowerCase() : null,
                    label: formatDayTitle(date),
                    today: key == dayKey(widget.days.first),
                    inRange: inRange.contains(key),
                    open: widget.openKeys.contains(key),
                    selected: key == widget.selected,
                    shine: _shine,
                    // Posición de la celda dentro del barrido compartido.
                    offset: (col + row * .5) * (cellWidth + _gap),
                    sweep: box.maxWidth * 1.3,
                    onTap: () => widget.onSelect(key),
                  );
                }()),
            ]),
        ]);
      }),
    ]);
  }
}

class _DayCell extends StatefulWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.height,
    required this.month,
    required this.label,
    required this.today,
    required this.inRange,
    required this.open,
    required this.selected,
    required this.shine,
    required this.offset,
    required this.sweep,
    required this.onTap,
  });

  final int day;
  final double height;
  final String? month;
  final String label;
  final bool today, inRange, open, selected;
  final Animation<double> shine;
  final double offset, sweep;
  final VoidCallback onTap;

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> {
  bool _hover = false;

  Rect _sheenRect(Rect r) =>
      Rect.fromLTWH(r.left - widget.shine.value * widget.sweep - widget.offset, r.top, widget.sweep, r.height);

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final sel = widget.selected;
    final open = widget.open;
    const onGold = Color(0xFF2A1D05);

    Widget number = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(
        '${widget.day}',
        style: context.at
            .d(widget.height * .46, weight: FontWeight.w700, height: 1, color: sel ? onGold : c.muted.withValues(alpha: open ? 1 : .45))
            .copyWith(fontFeatures: AureaText.tabular),
      ),
      if (widget.month != null || widget.today)
        Text(
          widget.month ?? 'hoy',
          style: TextStyle(fontSize: 11, height: 1.2, color: sel ? onGold : c.muted),
        ),
    ]);
    if (open && !sel) {
      number = AnimatedBuilder(
        animation: widget.shine,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (rect) => (c.isDark
                  ? goldSheen(c)
                  // Sobre blanco, el brillo de gold2 borra el número: barrido más profundo.
                  : LinearGradient(
                      colors: [c.gold, c.gold3, c.gold1, c.gold3, c.gold],
                      stops: const [0, .4, .55, .78, 1],
                      tileMode: TileMode.repeated,
                    ))
              .createShader(_sheenRect(rect)),
          child: child,
        ),
        child: number,
      );
    }

    Widget cell = AnimatedBuilder(
      animation: widget.shine,
      builder: (context, child) => AnimatedContainer(
        // El brillo del día elegido avanza cuadro a cuadro: sin interpolar.
        duration: sel ? Duration.zero : Motion.fast,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ARadius.btn),
          color: sel ? null : (open ? c.gold1.withValues(alpha: _hover ? .2 : .08) : Colors.transparent),
          gradient: sel ? goldSheen(c, transform: _Slide(-widget.shine.value * widget.sweep - widget.offset, widget.sweep)) : null,
          border: Border.all(
            color: sel ? c.gold2 : (open ? (_hover ? c.gold1 : c.lineStrong) : (widget.inRange ? c.line : Colors.transparent)),
          ),
          boxShadow: sel ? const [BoxShadow(color: Color(0x80C9A050), blurRadius: 16, offset: Offset(0, 4))] : null,
        ),
        child: child,
      ),
      child: number,
    );
    if (sel) cell = Sparkle(child: cell).pop();

    return Semantics(
      button: open,
      enabled: open,
      selected: sel,
      label: widget.label,
      excludeSemantics: true,
      onTap: open ? widget.onTap : null,
      child: FocusableActionDetector(
        enabled: open,
        mouseCursor: open ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _hover = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open ? widget.onTap : null,
          child: cell,
        ),
      ),
    );
  }
}

/// Desplaza un gradiente de ancho [width] dentro de la celda, repitiéndolo.
class _Slide extends GradientTransform {
  const _Slide(this.dx, this.width);
  final double dx, width;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.identity()
    ..translateByDouble(dx, 0, 0, 1)
    ..scaleByDouble(width / bounds.width, 1, 1, 1);
}
