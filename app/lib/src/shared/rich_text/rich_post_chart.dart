import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/corner_clip.dart';

/// A small chart rendered from a `:::chart {json}` directive. Supports
/// `bar` and `line` charts with optional labels.
class ChartWidget extends StatelessWidget {
  const ChartWidget(this.data, {super.key});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = '${data['type'] ?? 'bar'}'.toLowerCase();
    final title = '${data['title'] ?? ''}'.trim();
    final labels = <String>[];
    final values = <double>[];
    void add(String label, double? value) {
      if (value == null) return;
      labels.add(label);
      values.add(value);
    }

    final points = data['points'];
    if (points is List && points.isNotEmpty) {
      for (var i = 0; i < points.length; i++) {
        final p = points[i];
        if (p is Map) {
          add('${p['label'] ?? p['x'] ?? p['name'] ?? i + 1}', _chartNum(p['value'] ?? p['y']));
        } else {
          add('${i + 1}', _chartNum(p));
        }
      }
    } else {
      final rawLabels = data['labels'] is List ? data['labels'] as List : const <dynamic>[];
      final raw = data['values'] is List ? data['values'] as List : const <dynamic>[];
      for (var i = 0; i < raw.length; i++) {
        add(i < rawLabels.length ? '${rawLabels[i]}' : '${i + 1}', _chartNum(raw[i]));
      }
    }
    if (values.isEmpty) return const SizedBox.shrink();
    final maxV = values.fold<double>(0, (a, b) => b.abs() > a ? b.abs() : a);
    final max = maxV <= 0 ? 1.0 : maxV;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.isFinite ? box.maxWidth : 280.0;
        return SizedBox(
          width: width,
          child: Container(
            padding: context.insets(const EdgeInsets.all(12)),
            decoration: context.surfaceDecoration(SurfaceRole.card, borderRadius: context.corners(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      type == 'line' ? AppIcons.chartLine : AppIcons.chartColumn,
                      size: context.iconSize(16),
                      color: scheme.primary,
                    ),
                    SizedBox(width: context.space(6)),
                    Expanded(
                      child: Text(
                        title.isNotEmpty
                            ? title
                            : (type == 'line' ? appL10n.data('Line chart') : appL10n.data('Bar chart')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(600)),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.space(10)),
                if (type == 'line')
                  SizedBox(
                    height: 88,
                    width: math.max(0.0, width - 24),
                    child: CustomPaint(
                      painter: _ChartPainter(type: type, values: values, color: scheme.primary),
                    ),
                  )
                else
                  for (var i = 0; i < values.length; i++)
                    Padding(
                      padding: context.insets(const EdgeInsets.only(bottom: 6)),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: context.text.small),
                            ),
                          ),
                          Expanded(
                            child: CornerClip(
                              corners: context.corners(4),
                              child: LinearProgressIndicator(
                                value: (values[i].abs() / max).clamp(0.02, 1),
                                minHeight: 8,
                                color: scheme.primary,
                                backgroundColor: scheme.primary.withValues(alpha: .12),
                              ),
                            ),
                          ),
                          SizedBox(width: context.space(8)),
                          Text(
                            _chartLabel(values[i]),
                            style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(600)),
                          ),
                        ],
                      ),
                    ),
                if (type == 'line' && labels.isNotEmpty) ...[
                  SizedBox(height: context.space(6)),
                  Text(
                    labels.join('  ·  '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

double? _chartNum(Object? v) {
  final d = v is num
      ? v.toDouble()
      : v is String
      ? double.tryParse(v.trim().replaceAll(',', ''))
      : null;
  // "NaN" and "Infinity" parse, but nothing can be drawn at them.
  return d != null && d.isFinite ? d : null;
}

String _chartLabel(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
  return v.toStringAsFixed(v.abs() >= 10 ? 1 : 2);
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.type, required this.values, required this.color});
  final String type;
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.fold<double>(0, (a, b) => b > a ? b : a);
    final max = maxV <= 0 ? 1.0 : maxV;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final step = size.width / values.length;
    if (type == 'line') {
      final points = [
        for (var i = 0; i < values.length; i++)
          Offset(step * i + step / 2, size.height - (values[i] / max) * (size.height - 8)),
      ];
      final line = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }
      final area = Path.from(line)
        ..lineTo(points.last.dx, size.height)
        ..lineTo(points.first.dx, size.height)
        ..close();
      canvas.drawPath(area, Paint()..color = color.withValues(alpha: .14));
      canvas.drawPath(
        line,
        paint
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
      for (final p in points) {
        canvas.drawCircle(p, 3, Paint()..color = color);
      }
      return;
    }
    final barWidth = size.width / values.length * 0.5;
    for (var i = 0; i < values.length; i++) {
      final h = (values[i] / max) * (size.height - 8);
      final x = step * i + step / 2;
      final rect = Rect.fromLTWH(x - barWidth / 2, size.height - h, barWidth, h);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => old.values != values || old.color != color || old.type != type;
}
