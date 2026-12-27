import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../palette.dart';
import '../values.dart';
import 'chart_frame.dart';
import 'chart_spec.dart';
import 'distribution_charts.dart';
import 'viz_canvas.dart';

/// A calendar heatmap (contribution graph): one cell per day, columns are
/// weeks, darker for more; month and weekday labels and a less–more scale.
class CalendarHeatmap extends StatelessWidget {
  const CalendarHeatmap({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final ChartSelect? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data']);
    final df = '${props['date'] ?? 'date'}', vf = '${props['value'] ?? 'value'}';
    final format = s(props['format']);
    final byDay = <String, (double, Map<String, dynamic>)>{};
    DateTime? last;
    for (final r in rows) {
      final d = asTime(field(r, df));
      if (d == null) continue;
      final day = DateTime(d.year, d.month, d.day);
      byDay[dayKey(day)] = ((byDay[dayKey(day)]?.$1 ?? 0) + asDouble(field(r, vf), 1), r);
      if (last == null || day.isAfter(last)) last = day;
    }
    final endProp = asTime(props['end']);
    final end = endProp != null ? DateTime(endProp.year, endProp.month, endProp.day) : (last ?? DateTime.now());
    final weeks = asInt(props['weeks'], 26).clamp(4, 53);
    // Columns start on Monday.
    final endWeekStart = end.subtract(Duration(days: end.weekday - 1));
    final start = endWeekStart.subtract(Duration(days: 7 * (weeks - 1)));
    final maxV = byDay.values.fold<double>(0, (m, v) => math.max(m, v.$1));
    final color = p.parse(props['color']) ?? p.accent;
    Color shade(double v) {
      if (v <= 0) return p.neutral;
      final t = maxV <= 0 ? 1.0 : (v / maxV);
      final step = (t * 4).ceil().clamp(1, 4);
      return Color.lerp(p.tonal(color, 1.6), color, (step - 1) / 3)!;
    }

    const labelW = 28.0, labelH = 16.0;
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final w = widthIn(box, weeks * 16.0 + labelW);
              final cell = ((w - labelW) / weeks).clamp(8.0, 22.0);
              final size = Size(labelW + cell * weeks, labelH + cell * 7);
              (int, int)? cellAt(Offset pos) {
                final c = ((pos.dx - labelW) / cell).floor(), r = ((pos.dy - labelH) / cell).floor();
                if (c < 0 || c >= weeks || r < 0 || r > 6) return null;
                return (c, r);
              }

              DateTime dayOf((int, int) cr) => start.add(Duration(days: cr.$1 * 7 + cr.$2));
              return Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: size.width,
                  child: VizCanvas(
                    height: size.height,
                    fallbackWidth: size.width,
                    onSelect: onSelect,
                    painter: (s, hover) =>
                        _CalHeatPainter(start, end, weeks, cell, labelW, labelH, byDay, shade, p, hover),
                    hitTest: (pos, s) {
                      final cr = cellAt(pos);
                      if (cr == null) return null;
                      final d = dayOf(cr);
                      if (d.isAfter(end)) return null;
                      final v = byDay[dayKey(d)];
                      return VizHit(
                        cr.$1 * 7 + cr.$2,
                        header: formatValue(d.toIso8601String(), 'date'),
                        items: [
                          LegendItem(context.l10n.value, shade(v?.$1 ?? 0), value: formatValue(v?.$1 ?? 0, format)),
                        ],
                        detail: {'date': dayKey(d), 'value': v?.$1 ?? 0, if (v != null) 'row': v.$2},
                      );
                    },
                  ),
                ),
              );
            },
          ),
          SizedBox(height: context.space(6)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.l10n.less, style: VizText.label(p)),
              SizedBox(width: context.space(6)),
              for (final v in [0.0, .25, .5, .75, 1.0])
                Container(
                  width: 11,
                  height: 11,
                  margin: context.insets(const EdgeInsets.only(right: 3)),
                  decoration: ShapeDecoration(
                    color: shade(v * maxV + (v == 0 ? 0 : 1e-9)),
                    shape: context.style.shapeOf(context.corners(3)),
                  ),
                ),
              SizedBox(width: context.space(3)),
              Text(context.l10n.more, style: VizText.label(p)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalHeatPainter extends CustomPainter {
  _CalHeatPainter(
    this.start,
    this.end,
    this.weeks,
    this.cell,
    this.labelW,
    this.labelH,
    this.byDay,
    this.shade,
    this.p,
    this.hover,
  );
  final DateTime start, end;
  final int weeks;
  final double cell, labelW, labelH;
  final Map<String, (double, Map<String, dynamic>)> byDay;
  final Color Function(double) shade;
  final VizPalette p;
  final int? hover;

  @override
  void paint(Canvas canvas, Size size) {
    final style = VizText.label(p).copyWith(fontSize: 10);
    for (final (r, l) in [(0, 'Mon'), (2, 'Wed'), (4, 'Fri')]) {
      paintText(canvas, l, Offset(0, labelH + cell * (r + .5)), style, valign: 0);
    }
    var lastMonth = -1;
    final radius = Radius.circular(math.max(2, cell * 0.22));
    for (var c = 0; c < weeks; c++) {
      final weekStart = start.add(Duration(days: c * 7));
      if (weekStart.month != lastMonth) {
        if (c < weeks - 1 || lastMonth == -1) {
          paintText(
            canvas,
            appL10n.data(monthNames[weekStart.month - 1].substring(0, 3)),
            Offset(labelW + c * cell, 0),
            style,
          );
        }
        lastMonth = weekStart.month;
      }
      for (var r = 0; r < 7; r++) {
        final d = weekStart.add(Duration(days: r));
        if (d.isAfter(end)) continue;
        final rect = Rect.fromLTWH(labelW + c * cell + 1.5, labelH + r * cell + 1.5, cell - 3, cell - 3);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), Paint()..color = shade(byDay[dayKey(d)]?.$1 ?? 0));
        if (hover == c * 7 + r) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.inflate(1), radius),
            Paint()
              ..color = p.textPrimary
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CalHeatPainter old) => old.hover != hover || old.byDay != byDay || old.cell != cell;
}
