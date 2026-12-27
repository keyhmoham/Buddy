import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import 'app_widgets.dart';
import 'charts/viz_canvas.dart';
import 'palette.dart';
import 'values.dart';

/// A month calendar: days with event dots, today ringed, the selected day
/// filled, prev/next month; the selected day's events listed below.
/// Events: `select` `{date, events}`, `change` `{month}`.
class KitCalendar extends StatefulWidget {
  const KitCalendar({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  State<KitCalendar> createState() => _KitCalendarState();
}

class _KitCalendarState extends State<KitCalendar> {
  late DateTime _month;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    _fromProps();
  }

  void _fromProps() {
    _selected = asTime(widget.props['selected']);
    final m = asTime(
      widget.props['month'] is String && '${widget.props['month']}'.length == 7
          ? '${widget.props['month']}-01'
          : widget.props['month'],
    );
    final base = m ?? _selected ?? DateTime.now();
    _month = DateTime(base.year, base.month);
  }

  @override
  void didUpdateWidget(KitCalendar old) {
    super.didUpdateWidget(old);
    if (old.props['selected'] != widget.props['selected'] || old.props['month'] != widget.props['month']) _fromProps();
  }

  void _go(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    fire(widget.on, 'change', {'month': dayKey(_month).substring(0, 7)});
  }

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final events = <String, List<Map<String, dynamic>>>{};
    for (final e in asRows(widget.props['events'])) {
      final d = asTime(e['date'] ?? e['start']);
      if (d != null) (events[dayKey(d)] ??= []).add(e);
    }
    final sundayFirst = widget.props['firstDay'] == 'sunday';
    final first = _month;
    final lead = sundayFirst ? first.weekday % 7 : first.weekday - 1;
    final days = DateTime(first.year, first.month + 1, 0).day;
    final cells = ((lead + days) / 7).ceil() * 7;
    final today = DateTime.now();
    final names = sundayFirst ? ['S', 'M', 'T', 'W', 'T', 'F', 'S'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final selKey = _selected == null ? null : dayKey(_selected!);
    final listed = selKey == null ? const <Map<String, dynamic>>[] : (events[selKey] ?? const []);
    Color colorOf(Map<String, dynamic> e) => p.parse(e['color'] ?? e['status']) ?? p.accent;

    final grid = LayoutBuilder(
      builder: (context, box) {
        final w = widthIn(box, 336);
        final cell = math.min(56.0, w / 7);
        return SizedBox(
          width: cell * 7,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (final n in names)
                    SizedBox(
                      width: cell,
                      height: 28,
                      child: Center(
                        child: Text(n, style: theme.textTheme.labelMedium?.copyWith(color: s.onSurfaceVariant)),
                      ),
                    ),
                ],
              ),
              for (var r = 0; r < cells / 7; r++)
                Row(
                  children: [
                    for (var c = 0; c < 7; c++)
                      () {
                        final day = r * 7 + c - lead + 1;
                        if (day < 1 || day > days) return SizedBox(width: cell, height: cell);
                        final d = DateTime(first.year, first.month, day);
                        final k = dayKey(d);
                        final sel = k == selKey;
                        final isToday = k == dayKey(today);
                        final evs = events[k] ?? const [];
                        return SizedBox(
                          width: cell,
                          height: cell,
                          child: Center(
                            child: InkResponse(
                              radius: cell / 2,
                              onTap: () {
                                setState(() => _selected = d);
                                fire(widget.on, 'select', {'date': k, 'events': evs});
                              },
                              child: AnimatedContainer(
                                duration: context.motion(220),
                                curve: context.motionCurve,
                                width: cell - 6,
                                height: cell - 6,
                                decoration: ShapeDecoration(
                                  color: sel ? s.primary : Colors.transparent,
                                  shape: context.style.shapeOf(
                                    BorderRadius.circular(sel ? (cell - 6) * 0.32 : cell),
                                    side: isToday && !sel ? BorderSide(color: s.primary, width: 1.5) : BorderSide.none,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$day',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: sel || isToday ? context.weight(700) : FontWeight.w400,
                                        color: sel ? s.onPrimary : (isToday ? s.primary : s.onSurface),
                                      ),
                                    ),
                                    if (evs.isNotEmpty)
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          for (final e in evs.take(3))
                                            Container(
                                              width: 5,
                                              height: 5,
                                              margin: context.insetsDirectional(
                                                const EdgeInsetsDirectional.only(top: 3, start: 1, end: 1),
                                              ),
                                              decoration: BoxDecoration(
                                                color: sel ? s.onPrimary : colorOf(e),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }(),
                  ],
                ),
            ],
          ),
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '${appL10n.data(monthNames[_month.month - 1])} ${_month.year}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: context.weight(700)),
              ),
            ),
            SizedBox(width: context.space(12)),
            IconButton.filledTonal(
              onPressed: () => _go(-1),
              icon: const Icon(AppIcons.chevronBack),
              tooltip: context.l10n.previousMonth,
            ),
            SizedBox(width: context.space(4)),
            IconButton.filledTonal(
              onPressed: () => _go(1),
              icon: const Icon(AppIcons.chevronForward),
              tooltip: context.l10n.nextMonth,
            ),
          ],
        ),
        SizedBox(height: context.space(8)),
        grid,
        if (asBool(widget.props['showEvents'], true) && listed.isNotEmpty) ...[
          SizedBox(height: context.space(12)),
          for (final e in listed)
            Container(
              margin: context.insets(const EdgeInsets.only(bottom: 6)),
              padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 10)),
              decoration: ShapeDecoration(
                color: context.surfaceColor(SurfaceRole.inset),
                shape: context.style.shapeOf(context.corners(16)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 4,
                    height: 32,
                    decoration: ShapeDecoration(color: colorOf(e), shape: context.style.shapeOf(context.corners(2))),
                  ),
                  SizedBox(width: context.space(12)),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(asText(e['title'] ?? e['label']), style: theme.textTheme.titleSmall),
                        if (e['time'] != null || e['subtitle'] != null)
                          Text(
                            asText(e['time'] ?? e['subtitle']),
                            style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
