/// Distributions, parts, progress against targets and calendars: box plot,
/// bullet chart, segmented bar, radial bars (activity rings), sunburst,
/// calendar heatmap and word cloud.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../palette.dart';
import '../values.dart';
import 'chart_frame.dart';
import 'chart_spec.dart';
import 'viz_canvas.dart';

String? s(Object? v) => v == null ? null : '$v';

double _quantile(List<double> sorted, double q) {
  if (sorted.isEmpty) return 0;
  final pos = (sorted.length - 1) * q;
  final i = pos.floor(), f = pos - i;
  return i + 1 < sorted.length ? sorted[i] + (sorted[i + 1] - sorted[i]) * f : sorted[i];
}

class _Box {
  _Box(this.label, this.min, this.q1, this.median, this.q3, this.max, this.outliers, this.row, this.color);
  final String label;
  final double min, q1, median, q3, max;
  final List<double> outliers;
  final Map<String, dynamic> row;
  final Color color;
}

/// Box plots: per row either raw samples (`values: [...]`, outliers past
/// 1.5 IQR shown as dots) or the five numbers (`min q1 median q3 max`).
class BoxPlotChart extends StatelessWidget {
  const BoxPlotChart({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final ChartSelect? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data']);
    final lf = '${props['label'] ?? props['x'] ?? 'label'}';
    final format = s(props['format'] ?? props['yFormat']);
    final height = asDouble(props['height'], 240).clamp(140, 800).toDouble();
    final boxes = <_Box>[];
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      final label = formatValue(field(r, lf) ?? '${i + 1}', null);
      final color =
          p.parse(r['color']) ??
          (rows.length <= VizPalette.maxSeries && asBool(props['colorful']) ? p.series(i) : p.accent);
      final samples = [
        for (final v in asList(r['values'] ?? r['samples'])) asNum(v)?.toDouble(),
      ].whereType<double>().toList()..sort();
      if (samples.isNotEmpty) {
        final q1 = _quantile(samples, .25), q3 = _quantile(samples, .75), iqr = q3 - q1;
        final inside = samples.where((v) => v >= q1 - 1.5 * iqr && v <= q3 + 1.5 * iqr).toList();
        boxes.add(
          _Box(
            label,
            inside.first,
            q1,
            _quantile(samples, .5),
            q3,
            inside.last,
            samples.where((v) => v < q1 - 1.5 * iqr || v > q3 + 1.5 * iqr).toList(),
            r,
            color,
          ),
        );
      } else {
        final n = [
          for (final k in ['min', 'q1', 'median', 'q3', 'max']) asNum(r[k])?.toDouble(),
        ];
        if (n.any((v) => v == null)) continue;
        boxes.add(
          _Box(
            label,
            n[0]!,
            n[1]!,
            n[2]!,
            n[3]!,
            n[4]!,
            [for (final v in asList(r['outliers'])) asNum(v)?.toDouble()].whereType<double>().toList(),
            r,
            color,
          ),
        );
      }
    }
    if (boxes.isEmpty) {
      return ChartFrame(
        title: s(props['title']),
        child: NoData(height: height),
      );
    }
    final all = boxes.expand((b) => [b.min, b.max, ...b.outliers]);
    final ticks = niceTicks(all.reduce(math.min), all.reduce(math.max));
    Rect plotOf(Size s) => Rect.fromLTRB(44, 8, s.width - 4, s.height - 24);
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: VizCanvas(
        height: height,
        onSelect: onSelect,
        painter: (size, hover) => _BoxPainter(boxes, ticks, plotOf(size), p, hover, format),
        hitTest: (pos, size) {
          final plot = plotOf(size);
          final i = ((pos.dx - plot.left) / (plot.width / boxes.length)).floor();
          if (i < 0 || i >= boxes.length) return null;
          final b = boxes[i];
          String f(double v) => formatValue(v, format);
          return VizHit(
            i,
            header: b.label,
            items: [
              LegendItem(context.l10n.max, b.color, value: f(b.max)),
              LegendItem('Q3', b.color, value: f(b.q3)),
              LegendItem(context.l10n.median, b.color, value: f(b.median)),
              LegendItem('Q1', b.color, value: f(b.q1)),
              LegendItem(context.l10n.min3, b.color, value: f(b.min)),
              if (b.outliers.isNotEmpty) LegendItem(context.l10n.outliers, p.other, value: '${b.outliers.length}'),
            ],
            detail: {
              'row': b.row,
              'label': b.label,
              'median': b.median,
              'q1': b.q1,
              'q3': b.q3,
              'min': b.min,
              'max': b.max,
            },
          );
        },
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.boxes, this.ticks, this.plot, this.p, this.hover, this.format);
  final List<_Box> boxes;
  final List<double> ticks;
  final Rect plot;
  final VizPalette p;
  final int? hover;
  final String? format;

  @override
  void paint(Canvas canvas, Size size) {
    final lo = ticks.first, hi = ticks.last == ticks.first ? ticks.first + 1 : ticks.last;
    double y(double v) => plot.bottom - (v - lo) / (hi - lo) * plot.height;
    for (final t in ticks) {
      canvas.drawLine(Offset(plot.left, y(t)), Offset(plot.right, y(t)), Paint()..color = p.grid);
      paintText(
        canvas,
        formatValue(t, format ?? 'compact'),
        Offset(plot.left - 6, y(t)),
        VizText.label(p),
        align: 1,
        valign: 0,
      );
    }
    final band = plot.width / boxes.length;
    final w = math.min(48.0, band * 0.5);
    for (var i = 0; i < boxes.length; i++) {
      final b = boxes[i];
      final cx = plot.left + band * (i + .5);
      if (hover == i) {
        canvas.drawRect(
          Rect.fromLTRB(plot.left + band * i, plot.top, plot.left + band * (i + 1), plot.bottom),
          Paint()..color = p.hover,
        );
      }
      final line = Paint()
        ..color = b.color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx, y(b.max)), Offset(cx, y(b.q3)), line);
      canvas.drawLine(Offset(cx, y(b.q1)), Offset(cx, y(b.min)), line);
      canvas.drawLine(Offset(cx - w / 4, y(b.max)), Offset(cx + w / 4, y(b.max)), line);
      canvas.drawLine(Offset(cx - w / 4, y(b.min)), Offset(cx + w / 4, y(b.min)), line);
      final box = RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - w / 2, y(b.q3), cx + w / 2, y(b.q1)),
        const Radius.circular(8),
      );
      canvas.drawRRect(box, Paint()..color = p.tonal(b.color, 1.8));
      canvas.drawRRect(
        box,
        Paint()
          ..color = b.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(cx - w / 2, y(b.median)),
        Offset(cx + w / 2, y(b.median)),
        Paint()
          ..color = p.onTonal(b.color)
          ..strokeWidth = 3,
      );
      for (final o in b.outliers) {
        canvas.drawCircle(
          Offset(cx, y(o)),
          3.5,
          Paint()
            ..color = b.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      paintText(canvas, b.label, Offset(cx, plot.bottom + 6), VizText.label(p), align: 0, maxWidth: band - 2);
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.hover != hover || old.boxes != boxes || old.plot != plot;
}

/// Bullet charts: a value against a target over qualitative ranges, one
/// row per item (`items: [{label, value, target, ranges, max}]`, or the
/// same props for a single bullet).
class BulletChart extends StatelessWidget {
  const BulletChart({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final items = props['items'] is List ? asRows(props['items']) : [props];
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final it in items) ...[
            _bullet(p, it, s(it['format'] ?? props['format'])),
            SizedBox(height: context.space(14)),
          ],
        ]..removeLast(),
      ),
    );
  }

  Widget _bullet(VizPalette p, Map<String, dynamic> it, String? format) {
    final value = asDouble(it['value'], 0);
    final target = asNum(it['target'])?.toDouble();
    final ranges = [for (final r in asList(it['ranges'])) asNum(r)?.toDouble()].whereType<double>().toList()..sort();
    final max = asNum(it['max'])?.toDouble() ?? [value, target ?? 0, ...ranges].reduce(math.max) * 1.08;
    final color = p.parse(it['color'] ?? it['status']) ?? p.accent;
    final met = target == null || value >= target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                asText(it['label']),
                overflow: TextOverflow.ellipsis,
                style: VizText.title(p).copyWith(fontSize: 14),
              ),
            ),
            Text(
              formatValue(value, format),
              style: VizText.value(p).copyWith(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            if (target != null) Text('  / ${formatValue(target, format)}', style: VizText.subtitle(p)),
            if (target != null) ...[
              const SizedBox(width: 6),
              Icon(met ? AppIcons.circleCheck : AppIcons.circle, size: 16, color: met ? VizPalette.good : p.textMuted),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 22,
          child: LayoutBuilder(
            builder: (context, box) {
              final w = widthIn(box, 240);
              double x(double v) => (v / (max <= 0 ? 1 : max)).clamp(0.0, 1.0) * w;
              return SizedBox(
                width: w,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Ranges, darkest first so lighter bands sit on top of their start.
                    Positioned.fill(
                      child: Container(
                        decoration: ShapeDecoration(
                          color: p.neutral,
                          shape: context.style.shapeOf(context.corners(11)),
                        ),
                      ),
                    ),
                    for (var k = ranges.length - 1; k >= 0; k--)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: x(ranges[k]),
                        child: Container(
                          decoration: ShapeDecoration(
                            color: Color.lerp(p.neutral, p.textMuted, 0.18 + 0.16 * (ranges.length - 1 - k)),
                            shape: context.style.shapeOf(context.corners(11)),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      top: 6,
                      bottom: 6,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: x(value)),
                        duration: context.motion(700),
                        curve: context.motionCurve,
                        builder: (context, v, _) => Container(
                          width: v,
                          decoration: ShapeDecoration(color: color, shape: context.style.shapeOf(context.corners(5))),
                        ),
                      ),
                    ),
                    if (target != null)
                      Positioned(
                        left: x(target) - 2,
                        top: -3,
                        bottom: -3,
                        child: Container(
                          width: 4,
                          decoration: ShapeDecoration(
                            color: p.textPrimary,
                            shape: context.style.shapeOf(context.corners(2)),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One bar split into parts (a distribution): rounded, 2px gaps, the
/// categorical colors, and a legend with each part's value and share.
class SegmentedBar extends StatelessWidget {
  const SegmentedBar({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final ChartSelect? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data'] ?? props['values']);
    final lf = '${props['label'] ?? 'label'}', vf = '${props['value'] ?? 'value'}';
    final format = s(props['format']);
    final parts = <(int, String, double, Color)>[];
    for (var i = 0; i < rows.length; i++) {
      final v = asNum(field(rows[i], vf))?.toDouble() ?? 0;
      if (v <= 0) continue;
      parts.add((
        i,
        formatValue(field(rows[i], lf) ?? '${i + 1}', null),
        v,
        p.parse(rows[i]['color'] ?? rows[i]['status']) ?? p.series(parts.length),
      ));
    }
    final total = parts.fold<double>(0, (s, x) => s + x.$3);
    final thickness = asSize(props['thickness'], 14);
    if (total <= 0) return ChartFrame(title: s(props['title']), child: const NoData(height: 40));
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final w = widthIn(box, 280);
              final gaps = 3.0 * (parts.length - 1);
              return SizedBox(
                width: w,
                height: thickness,
                child: Row(
                  children: [
                    for (final (n, part) in parts.indexed) ...[
                      if (n > 0) SizedBox(width: context.space(3)),
                      GestureDetector(
                        onTap: onSelect == null
                            ? null
                            : () => onSelect!({
                                'index': part.$1,
                                'row': rows[part.$1],
                                'label': part.$2,
                                'value': part.$3,
                              }),
                        child: Tooltip(
                          message:
                              '${part.$2}: ${formatValue(part.$3, format)} (${formatValue(part.$3 / total, 'percent:0')})',
                          child: Container(
                            width: math.max(3, (w - gaps) * part.$3 / total),
                            decoration: ShapeDecoration(
                              color: part.$4,
                              shape: context.style.shapeOf(
                                BorderRadius.horizontal(
                                  left: Radius.circular(n == 0 ? thickness / 2 : 3),
                                  right: Radius.circular(n == parts.length - 1 ? thickness / 2 : 3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          if (asBool(props['legend'], true)) ...[
            SizedBox(height: context.space(10)),
            Wrap(
              spacing: context.space(16),
              runSpacing: context.space(6),
              children: [
                for (final part in parts)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Swatch(color: part.$4),
                      SizedBox(width: context.space(6)),
                      Text(part.$2, style: VizText.label(p).copyWith(fontSize: 12)),
                      SizedBox(width: context.space(6)),
                      Text(
                        asBool(props['showPercent'], true)
                            ? formatValue(part.$3 / total, 'percent:0')
                            : formatValue(part.$3, format),
                        style: VizText.value(p),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
