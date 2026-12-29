import 'package:flutter/material.dart';

import '../theme/aurea_tokens.dart';
import '../theme/motion.dart';
import 'aurea_icons.dart';
import 'feedback.dart';

/// Encabezado de tarjeta: `.eyebrow` + título en serif (`display text-2xl`).
class CardTitle extends StatelessWidget {
  const CardTitle({super.key, this.eyebrow, required this.title, this.trailing, this.bottom = 12});
  final String? eyebrow;
  final String title;
  final Widget? trailing;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final t = context.at;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (eyebrow != null) Text(eyebrow!.toUpperCase(), style: t.eyebrow),
            Text(title, style: t.d(24)),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}

/// Texto `.eyebrow` suelto.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: context.at.eyebrow.copyWith(color: color));
}

/// Tarjeta KPI del tablero (`card card-hover p-4`).
class StatTile extends StatefulWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.format = CountFormat.integer,
    this.detail,
    this.valueColor,
    this.size = 24.8,
  });
  final String label;
  final num value;
  final AI icon;
  final CountFormat format;
  final String? detail;
  final Color? valueColor;
  final double size;

  @override
  State<StatTile> createState() => _StatTileState();
}

class _StatTileState extends State<StatTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final t = context.at;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.gem,
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(ARadius.card),
          border: Border.all(color: _hover ? c.lineStrong : c.line),
          boxShadow: _hover ? c.shadow2 : c.shadow1,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(widget.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.2, letterSpacing: 1.57, fontWeight: FontWeight.w600, color: c.muted)),
            ),
            AIcon(widget.icon, size: 16, color: c.gold),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUp(widget.value,
                format: widget.format, style: t.d(widget.size, color: widget.valueColor).copyWith(letterSpacing: -.3)),
          ),
          if (widget.detail != null) ...[
            const SizedBox(height: 4),
            Text(widget.detail!, maxLines: 2, style: TextStyle(fontSize: 12, color: c.muted)),
          ],
        ]),
      ),
    );
  }
}

/// `.tab` dentro de un contenedor `rounded-2xl bg-surface2 border p-1`.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({super.key, required this.tabs, required this.value, required this.onChanged});
  final List<(T, String)> tabs;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
          for (final (v, label) in tabs)
            _Tab(label: label, selected: v == value, onTap: () => onChanged(v)),
        ]),
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final sel = widget.selected;
    return Semantics(
      selected: sel,
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 14.4, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? c.surface : (_hover ? c.surface2 : Colors.transparent),
              borderRadius: BorderRadius.circular(11.2),
              border: Border.all(color: sel ? c.lineStrong : Colors.transparent),
              boxShadow: sel ? c.shadow1 : null,
            ),
            child: Text(widget.label,
                style: TextStyle(
                  fontSize: 13.6,
                  fontWeight: FontWeight.w600,
                  color: sel || _hover ? c.ink : c.muted,
                )),
          ),
        ),
      ),
    );
  }
}

/// `.navlink` — activo con degradado dorado y barra lateral; hover desplaza 2 px.
class NavItem extends StatefulWidget {
  const NavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showLabel = true,
    this.trailing,
    this.leading,
    this.subtitle,
    this.highlight,
    this.indicator,
  });
  final AI? icon;

  /// Color del fondo del ítem activo y de su barra lateral; por defecto, el acento del tema.
  final Color? highlight;
  final Color? indicator;
  final Widget? leading;
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool showLabel;
  final Widget? trailing;

  @override
  State<NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final sel = widget.selected;
    final item = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Motion.gem,
      transform: Matrix4.translationValues(_hover && !sel ? 2 : 0, 0, 0),
      padding: EdgeInsets.symmetric(horizontal: widget.showLabel ? 12.8 : 0, vertical: 9.6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.8),
        color: !sel && _hover ? c.surface2 : null,
        gradient: sel
            ? LinearGradient(colors: [(widget.highlight ?? c.gold1).withValues(alpha: .22), (widget.highlight ?? c.gold1).withValues(alpha: .04)])
            : null,
      ),
      child: Row(
        mainAxisAlignment: widget.showLabel ? MainAxisAlignment.start : MainAxisAlignment.center,
        spacing: 12.8,
        children: [
          ?widget.leading,
          if (widget.icon != null) AIcon(widget.icon!, color: sel || _hover ? c.ink : c.ink2),
          if (widget.showLabel)
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.4,
                      fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                      color: sel || _hover ? c.ink : c.ink2,
                    )),
                if (widget.subtitle != null)
                  Text(widget.subtitle!, maxLines: 1, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
          if (widget.showLabel) ?widget.trailing,
        ],
      ),
    );
    return Semantics(
      selected: sel,
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Stack(clipBehavior: Clip.none, children: [
            item,
            // ::before — barra dorada a la izquierda del ítem activo
            if (sel)
              Positioned(
                left: -8,
                top: 0,
                bottom: 0,
                child: FractionallySizedBox(
                  heightFactor: .56,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: widget.indicator != null ? [widget.indicator!, widget.indicator!] : [c.gold2, c.gold3],
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// `.timeline` — línea dorada vertical con nodos circulares.
class TimelineList extends StatelessWidget {
  const TimelineList({super.key, required this.items});
  final List<TimelineEntry> items;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Stack(children: [
      Positioned(
        left: 14.2,
        top: 8,
        bottom: 8,
        child: Container(
          width: 2,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.gold1, c.line]),
          ),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          for (final e in items)
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: -40,
                  top: 2,
                  child: Container(
                    width: 30.4,
                    height: 30.4,
                    decoration: BoxDecoration(
                      color: c.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: e.color ?? c.gold1, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: AIcon(e.icon, size: 14, color: e.color ?? c.gold),
                  ),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  Text(e.subtitle, style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: AureaText.tabular)),
                ]),
              ]),
            ),
        ],
      ),
    ]);
  }
}

class TimelineEntry {
  const TimelineEntry({required this.title, required this.subtitle, this.icon = AI.tag, this.color});
  final String title;
  final String subtitle;
  final AI icon;
  final Color? color;
}

/// `.tbl` — tabla densa: encabezado en mayúsculas sobre surface-2, hover oro 8 %.
class DenseTable extends StatelessWidget {
  const DenseTable({super.key, required this.columns, required this.rows, this.onRowTap});
  final List<DenseColumn> columns;
  final List<List<Widget>> rows;
  final ValueChanged<int>? onRowTap;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    Widget cell(Widget w, DenseColumn col, {bool header = false}) {
      final aligned = Align(alignment: col.numeric ? Alignment.centerRight : Alignment.centerLeft, child: w);
      final padded = Padding(padding: const EdgeInsets.symmetric(horizontal: 14.4, vertical: 11.2), child: aligned);
      return col.flex == null ? SizedBox(width: col.width ?? 120, child: padded) : Expanded(flex: col.flex!, child: padded);
    }

    final header = Container(
      decoration: BoxDecoration(color: c.surface2, border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        for (final col in columns)
          cell(
            Text(col.label.toUpperCase(),
                style: TextStyle(fontSize: 10.9, letterSpacing: 1.3, color: c.muted, fontWeight: FontWeight.w600)),
            col,
            header: true,
          ),
      ]),
    );

    return LayoutBuilder(builder: (context, box) {
      final minWidth = columns.fold<double>(0, (t, col) => t + (col.width ?? col.minWidth));
      final table = SizedBox(
        width: box.maxWidth.isFinite && box.maxWidth > minWidth ? box.maxWidth : minWidth,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          header,
          for (var i = 0; i < rows.length; i++)
            _HoverRow(
              last: i == rows.length - 1,
              onTap: onRowTap == null ? null : () => onRowTap!(i),
              child: Row(children: [
                for (var j = 0; j < columns.length; j++)
                  cell(DefaultTextStyle.merge(
                      style: TextStyle(fontSize: 14, fontFeatures: columns[j].numeric ? AureaText.tabular : null),
                      child: rows[i][j]), columns[j]),
              ]),
            ),
        ]),
      );
      return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
    });
  }
}

class DenseColumn {
  const DenseColumn(this.label, {this.flex = 1, this.width, this.numeric = false, this.minWidth = 110});
  const DenseColumn.fixed(this.label, double this.width, {this.numeric = false})
      : flex = null,
        minWidth = 0;
  final String label;
  final int? flex;
  final double? width;
  final bool numeric;
  final double minWidth;
}

class _HoverRow extends StatefulWidget {
  const _HoverRow({required this.child, required this.last, this.onTap});
  final Widget child;
  final bool last;
  final VoidCallback? onTap;

  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: Motion.fast,
          decoration: BoxDecoration(
            color: _hover ? c.gold1.withValues(alpha: .08) : Colors.transparent,
            border: widget.last ? null : Border(bottom: BorderSide(color: c.line)),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Barra de progreso fina (`h-2 rounded-full bg-surface2` con relleno oro, 700 ms).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.height = 8, this.color});
  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: height,
        color: c.surface2,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: const Duration(milliseconds: 700),
          curve: Motion.gem,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(color: color ?? c.gold1, borderRadius: BorderRadius.circular(99)),
            ),
          ),
        ),
      ),
    );
  }
}
