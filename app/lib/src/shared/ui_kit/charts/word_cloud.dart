import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../palette.dart';
import '../values.dart';
import 'chart_frame.dart';
import 'chart_spec.dart';
import 'distribution_charts.dart';
import 'viz_canvas.dart';

class _Word {
  _Word(this.text, this.value, this.row, this.index);
  final String text;
  final double value;
  final Map<String, dynamic> row;
  final int index;
  Rect rect = Rect.zero;
  double size = 12;
  Color color = Colors.black;
}

/// A word cloud: words sized by weight, placed on a spiral from the center
/// without overlapping.
class WordCloud extends StatelessWidget {
  const WordCloud({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final ChartSelect? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data'] ?? props['words']);
    final tf = '${props['label'] ?? props['text'] ?? 'text'}', vf = '${props['value'] ?? 'value'}';
    final height = asDouble(props['height'], 220).clamp(100, 800).toDouble();
    final words = <_Word>[];
    for (var i = 0; i < rows.length; i++) {
      final t = asText(field(rows[i], tf) ?? rows[i]['label'] ?? rows[i]['word']);
      if (t.isEmpty) continue;
      words.add(_Word(t, asDouble(field(rows[i], vf) ?? rows[i]['weight'], 1), rows[i], i));
    }
    words.sort((a, b) => b.value.compareTo(a.value));
    final shown = words.take(asCount(props['max'], 60)).toList();
    if (shown.isEmpty) {
      return ChartFrame(
        title: s(props['title']),
        child: NoData(height: height),
      );
    }
    final hi = shown.first.value, lo = shown.last.value;
    final colorful = asBool(props['colorful'], true);
    Size? laid;
    void layout(Size s) {
      if (laid == s) return;
      laid = s;
      final placed = <Rect>[];
      final minF = asDouble(props['minSize'], 12), maxF = asDouble(props['maxSize'], math.min(44, s.width / 7));
      for (final (i, w) in shown.indexed) {
        final t = hi == lo ? 1.0 : math.sqrt((w.value - lo) / (hi - lo));
        w.size = minF + (maxF - minF) * t;
        w.color = colorful ? p.series(i % VizPalette.maxSeries) : Color.lerp(p.textMuted, p.accent, t)!;
        final m = measureText(w.text, TextStyle(fontSize: w.size, fontWeight: context.weight(700)));
        w.rect = Rect.zero;
        for (var k = 0; k < 900; k++) {
          final a = k * 0.35, r = 2.2 * a;
          final c = Offset(s.width / 2 + r * math.cos(a) * 1.6, s.height / 2 + r * math.sin(a));
          final rect = Rect.fromCenter(center: c, width: m.width + 6, height: m.height);
          if (rect.left < 0 || rect.right > s.width || rect.top < 0 || rect.bottom > s.height) continue;
          if (placed.any((o) => o.overlaps(rect))) continue;
          w.rect = rect;
          placed.add(rect);
          break;
        }
      }
    }

    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: VizCanvas(
        height: height,
        onSelect: onSelect,
        painter: (s, hover) {
          layout(s);
          return _CloudPainter(shown, hover, p);
        },
        hitTest: (pos, s) {
          layout(s);
          for (var i = 0; i < shown.length; i++) {
            if (shown[i].rect != Rect.zero && shown[i].rect.contains(pos)) {
              return VizHit(
                i,
                header: shown[i].text,
                items: [LegendItem(context.l10n.weight, shown[i].color, value: formatValue(shown[i].value, null))],
                detail: {'text': shown[i].text, 'value': shown[i].value, 'row': shown[i].row},
              );
            }
          }
          return null;
        },
      ),
    );
  }
}

class _CloudPainter extends CustomPainter {
  _CloudPainter(this.words, this.hover, this.p);
  final List<_Word> words;
  final int? hover;
  final VizPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (w.rect == Rect.zero) continue;
      paintText(
        canvas,
        w.text,
        w.rect.center,
        p.font(
          TextStyle(
            fontSize: w.size,
            fontWeight: FontWeight.w700,
            color: hover == null || hover == i ? w.color : w.color.withValues(alpha: 0.35),
          ),
        ),
        align: 0,
        valign: 0,
      );
    }
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.hover != hover || old.words != words;
}
