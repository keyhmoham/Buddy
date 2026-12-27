/// Charts on x/y axes: line, area, bar (vertical or horizontal, grouped or
/// stacked), scatter, bubble, candlestick and histogram. One value axis
/// always: two measures of different scale belong in two charts.
library;

import 'package:flutter/material.dart';

import '../palette.dart';
import '../values.dart';
import 'cartesian_painter.dart';
import 'chart_frame.dart';
import 'chart_spec.dart';

class CartesianChart extends StatefulWidget {
  const CartesianChart({super.key, required this.spec, this.onSelect});
  final ChartSpec spec;
  final ChartSelect? onSelect;

  @override
  State<CartesianChart> createState() => _CartesianChartState();
}

class _CartesianChartState extends State<CartesianChart> {
  Offset? _pointer;
  Hit? _hit;

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final p = VizPalette.of(context);
    final legend = (spec.legend ?? spec.series.length > 1) && !spec.isCandle
        ? [for (final s in spec.series) LegendItem(s.label, s.color, line: spec.isLine)]
        : const <LegendItem>[];
    if (spec.rows.isEmpty || spec.series.isEmpty) {
      return ChartFrame(
        title: spec.title,
        subtitle: spec.subtitle,
        child: NoData(height: spec.height),
      );
    }
    return ChartFrame(
      title: spec.title,
      subtitle: spec.subtitle,
      legend: legend,
      child: SizedBox(
        height: spec.height,
        child: LayoutBuilder(
          builder: (context, box) {
            // A chat bubble's column does not always pass a tight width.
            // An infinite width makes the plot rectangle unusable.
            final width = box.maxWidth.isFinite ? box.maxWidth : 280.0;
            final size = Size(width, spec.height);
            final ChartGeometry geo;
            try {
              geo = ChartGeometry(spec, size, p);
            } catch (_) {
              // Numbers no scale can hold (not finite, out of range).
              return ChartFallback(height: spec.height);
            }
            final hit = _hit;
            return SizedBox(
              width: width,
              height: spec.height,
              child: MouseRegion(
                onHover: (e) => _move(geo, e.localPosition),
                onExit: (_) => setState(() {
                  _pointer = null;
                  _hit = null;
                }),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    _move(geo, d.localPosition);
                    final h = _hit;
                    if (h != null) widget.onSelect?.call(_detail(h));
                  },
                  child: Stack(
                    children: [
                      Positioned.fill(child: CustomPaint(painter: CartesianPainter(geo, p, hit))),
                      if (hit != null && _pointer != null)
                        Positioned.fill(
                          child: CustomSingleChildLayout(delegate: TooltipLayout(_pointer!), child: _tooltip(hit, p)),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _move(ChartGeometry geo, Offset pos) {
    final hit = geo.hitTest(pos);
    if (hit == _hit && pos == _pointer) return;
    setState(() {
      _pointer = pos;
      _hit = hit;
    });
  }

  Map<String, dynamic> _detail(Hit h) {
    final spec = widget.spec;
    final s = h.series != null ? spec.series[h.series!] : null;
    return {
      'index': h.index,
      'row': spec.rows[h.index],
      'x': field(spec.rows[h.index], spec.xField),
      if (s != null) 'series': s.field,
      if (s != null) 'value': field(spec.rows[h.index], s.field),
    };
  }

  Widget _tooltip(Hit h, VizPalette p) {
    final spec = widget.spec;
    final row = spec.rows[h.index];
    if (spec.isCandle) {
      const names = ['Open', 'High', 'Low', 'Close'];
      final up = (spec.valueAt(h.index, spec.ohlc[3]) ?? 0) >= (spec.valueAt(h.index, spec.ohlc[0]) ?? 0);
      return ChartTooltip(
        header: spec.xLabelAt(h.index),
        items: [
          for (var i = 0; i < 4; i++)
            LegendItem(
              names[i],
              up ? VizPalette.good : VizPalette.critical,
              value: formatValue(field(row, spec.ohlc[i]), spec.yFormat),
            ),
        ],
      );
    }
    if (spec.isScatter) {
      final s = spec.series[h.series ?? 0];
      return ChartTooltip(
        header: s.label,
        items: [
          LegendItem(
            spec.xTitle ?? humanize(spec.xField),
            s.color,
            value: formatValue(field(row, spec.xField), spec.xFormat),
          ),
          LegendItem(spec.yTitle ?? s.label, s.color, value: formatValue(field(row, s.field), spec.yFormat)),
          if (spec.sizeField != null)
            LegendItem(humanize(spec.sizeField!), s.color, value: formatValue(field(row, spec.sizeField), null)),
        ],
      );
    }
    return ChartTooltip(
      header: spec.xLabelAt(h.index),
      items: [
        for (final s in spec.series)
          LegendItem(s.label, s.color, line: spec.isLine, value: formatValue(field(row, s.field), spec.yFormat)),
      ],
    );
  }
}
