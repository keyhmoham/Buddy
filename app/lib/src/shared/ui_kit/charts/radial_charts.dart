import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/theme/style_context.dart';
import '../palette.dart';
import '../values.dart';
import 'chart_frame.dart';
import 'chart_spec.dart';
import 'distribution_charts.dart';
import 'viz_canvas.dart';

/// Concentric progress rings (activity rings): one ring per row (`value`
/// of `max`, default 100), with an optional center figure and a legend.
class RadialBars extends StatelessWidget {
  const RadialBars({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data'] ?? props['values']);
    final size = asDouble(props['size'], 160).clamp(80, 480).toDouble();
    final format = s(props['format']);
    final rings = [
      for (var i = 0; i < rows.length && i < 6; i++)
        (
          asText(rows[i]['label'] ?? rows[i]['name']),
          asDouble(rows[i]['value'], 0),
          asDouble(rows[i]['max'] ?? props['max'], 100),
          p.parse(rows[i]['color']) ?? (i == 0 ? p.accent : p.series(i)),
        ),
    ];
    if (rings.isEmpty) return const NoData();
    final chart = TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(900),
      curve: context.motionCurve,
      builder: (context, t, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingsPainter(rings, t, p),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (props['centerLabel'] != null)
                  Text(
                    asText(props['centerLabel']),
                    style: VizText.value(p).copyWith(fontSize: size / 7, fontWeight: context.weight(700)),
                  ),
                if (props['centerCaption'] != null) Text(asText(props['centerCaption']), style: VizText.label(p)),
              ],
            ),
          ),
        ),
      ),
    );
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in rings)
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 3)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Swatch(color: r.$4),
                SizedBox(width: context.space(8)),
                Text(r.$1, style: VizText.label(p).copyWith(fontSize: 13)),
                SizedBox(width: context.space(8)),
                Text(
                  format != null
                      ? formatValue(r.$2, format)
                      : '${formatValue(r.$2, null)} / ${formatValue(r.$3, null)}',
                  style: VizText.value(p),
                ),
              ],
            ),
          ),
      ],
    );
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: asBool(props['legend'], true)
          ? Wrap(
              spacing: context.space(20),
              runSpacing: context.space(12),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [chart, legend],
            )
          : chart,
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.rings, this.t, this.p);
  final List<(String, double, double, Color)> rings;
  final double t;
  final VizPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final thick = math.min(outer / (rings.length * 1.45 + 0.6), outer * 0.22);
    for (var i = 0; i < rings.length; i++) {
      final r = outer - thick / 2 - i * thick * 1.25;
      final ring = rings[i];
      final rect = Rect.fromCircle(center: c, radius: r);
      final track = Paint()
        ..color = p.tonal(ring.$4, 1.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thick;
      canvas.drawCircle(c, r, track);
      final frac = (ring.$3 <= 0 ? 0.0 : ring.$2 / ring.$3) * t;
      if (frac <= 0) continue;
      final arc = Paint()
        ..color = ring.$4
        ..style = PaintingStyle.stroke
        ..strokeWidth = thick
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * math.min(frac, 0.999), false, arc);
      if (frac > 1) {
        // Past the goal: the overlap laps around again, slightly darker.
        canvas.drawArc(
          rect,
          -math.pi / 2,
          2 * math.pi * math.min(frac - 1, 0.999),
          false,
          arc..color = p.onTonal(ring.$4),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t || old.rings != rings;
}

class _Arc {
  _Arc(this.label, this.value, this.depth, this.a0, this.a1, this.color, this.path, this.node);
  final String label;
  final double value;
  final int depth;
  final double a0, a1;
  final Color color;
  final List<String> path;
  final Map<String, dynamic> node;
}

/// A sunburst: a hierarchy (`{label, value, children}`) as rings, the
/// root's children inside, each arc as wide as its value (leaves' values
/// sum up).
class SunburstChart extends StatelessWidget {
  const SunburstChart({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final ChartSelect? onSelect;

  static double _total(Object? n) {
    final m = asMap(n);
    final kids = asList(m['children']);
    if (kids.isEmpty) return math.max(0, asDouble(m['value'], 0));
    return kids.fold<double>(0, (s, k) => s + _total(k));
  }

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final data = props['data'];
    final roots = data is List ? data : asList(asMap(data)['children'] ?? data);
    final size = asDouble(props['size'] ?? props['height'], 260).clamp(120, 600).toDouble();
    final format = s(props['format']);
    final arcs = <_Arc>[];
    var depthMax = 0;
    void place(List<Object?> nodes, double a0, double a1, int depth, Color? parent, List<String> path) {
      final sum = nodes.fold<double>(0, (s, n) => s + _total(n));
      if (sum <= 0) return;
      var a = a0;
      for (var i = 0; i < nodes.length; i++) {
        final m = asMap(nodes[i]);
        final v = _total(m);
        if (v <= 0) continue;
        final span = (a1 - a0) * v / sum;
        final color =
            p.parse(m['color']) ??
            (parent == null
                ? p.series(i % VizPalette.maxSeries)
                : Color.lerp(parent, p.surface, 0.18 + 0.12 * (i % 3))!);
        final label = asText(m['label'] ?? m['name']);
        arcs.add(_Arc(label, v, depth, a, a + span, color, [...path, label], m));
        depthMax = math.max(depthMax, depth);
        place(asList(m['children']), a, a + span, depth + 1, color, [...path, label]);
        a += span;
      }
    }

    place(roots, 0, 2 * math.pi, 0, null, const []);
    if (arcs.isEmpty) {
      return ChartFrame(
        title: s(props['title']),
        child: NoData(height: size),
      );
    }
    final total = roots.fold<double>(0, (s, n) => s + _total(n));
    final hole = 0.28;
    double ringW(Size s) => (s.shortestSide / 2 * (1 - hole)) / (depthMax + 1);
    return ChartFrame(
      title: s(props['title']),
      subtitle: s(props['subtitle']),
      child: Center(
        child: VizCanvas(
          height: size,
          fallbackWidth: size,
          onSelect: onSelect,
          painter: (s, hover) => _SunPainter(
            arcs,
            hole,
            ringW(s),
            p,
            hover,
            formatValue(total, format ?? 'compact'),
            asText(props['centerCaption'] ?? 'Total'),
          ),
          hitTest: (pos, s) {
            final c = s.center(Offset.zero);
            final d = pos - c;
            final inner = s.shortestSide / 2 * hole;
            final depth = ((d.distance - inner) / ringW(s)).floor();
            if (depth < 0) return null;
            var a = math.atan2(d.dy, d.dx) + math.pi / 2;
            if (a < 0) a += 2 * math.pi;
            for (var i = 0; i < arcs.length; i++) {
              final arc = arcs[i];
              if (arc.depth == depth && a >= arc.a0 && a < arc.a1) {
                return VizHit(
                  i,
                  header: arc.path.join(' › '),
                  items: [
                    LegendItem(
                      formatValue(arc.value / total, 'percent:1'),
                      arc.color,
                      value: formatValue(arc.value, format),
                    ),
                  ],
                  detail: {
                    'label': arc.label,
                    'path': arc.path,
                    'value': arc.value,
                    'node': {
                      for (final e in arc.node.entries)
                        if (e.key != 'children') e.key: e.value,
                    },
                  },
                );
              }
            }
            return null;
          },
        ),
      ),
    );
  }
}

class _SunPainter extends CustomPainter {
  _SunPainter(this.arcs, this.hole, this.ringW, this.p, this.hover, this.center, this.caption);
  final List<_Arc> arcs;
  final double hole, ringW;
  final VizPalette p;
  final int? hover;
  final String center, caption;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final inner = size.shortestSide / 2 * hole;
    final hovered = hover == null ? null : arcs[hover!];
    for (var i = 0; i < arcs.length; i++) {
      final a = arcs[i];
      final r0 = inner + a.depth * ringW + 1.5, r1 = inner + (a.depth + 1) * ringW - 1.5;
      final gap = math.min(0.012, (a.a1 - a.a0) / 4);
      final s0 = a.a0 - math.pi / 2 + gap, s1 = a.a1 - math.pi / 2 - gap;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: r1), s0, s1 - s0, true)
        ..arcTo(Rect.fromCircle(center: c, radius: r0), s1, s0 - s1, false)
        ..close();
      final lit =
          hovered == null ||
          (hovered.path.length <= a.path.length &&
              a.path.take(hovered.path.length).join('\u0000') == hovered.path.join('\u0000'));
      canvas.drawPath(path, Paint()..color = a.color.withValues(alpha: lit ? 1 : 0.35));
    }
    paintText(
      canvas,
      center,
      c.translate(0, -2),
      VizText.value(p).copyWith(fontSize: math.max(12, inner / 2.6), fontWeight: FontWeight.w700),
      align: 0,
      valign: 1,
    );
    paintText(canvas, caption, c.translate(0, 2), VizText.label(p), align: 0, valign: -1);
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.hover != hover || old.arcs != arcs;
}
