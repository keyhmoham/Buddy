import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/capitalized.dart';
import '../../../elpian/core/lenient.dart';
import '../palette.dart';
import '../values.dart';

/// Called when a mark is tapped: `{index, row, x, series, value}`.
typedef ChartSelect = void Function(Map<String, dynamic> detail);

class SeriesSpec {
  const SeriesSpec(this.field, this.label, this.color);
  final String field;
  final String label;
  final Color color;
}

/// A chart's configuration, read from props.
class ChartSpec {
  ChartSpec({
    required this.type,
    required this.rows,
    required this.xField,
    required this.series,
    this.title,
    this.subtitle,
    this.stacked = false,
    this.horizontal = false,
    this.smooth = false,
    this.points = false,
    this.zero = false,
    this.valueLabels = false,
    this.legend,
    this.xFormat,
    this.yFormat,
    this.xTitle,
    this.yTitle,
    this.min,
    this.max,
    this.height = 240,
    this.sizeField,
    this.ohlc = const ['open', 'high', 'low', 'close'],
  });

  final String type;
  final List<Map<String, dynamic>> rows;
  final String xField;
  final List<SeriesSpec> series;
  final String? title;
  final String? subtitle;
  final bool stacked;
  final bool horizontal;
  final bool smooth;
  final bool points;
  final bool zero;
  final bool valueLabels;
  final bool? legend;
  final String? xFormat;
  final String? yFormat;
  final String? xTitle;
  final String? yTitle;
  final double? min;
  final double? max;
  final double height;
  final String? sizeField;
  final List<String> ohlc;

  bool get isBar => type == 'bar' || type == 'column' || type == 'histogram';
  bool get isLine => type == 'line' || type == 'area';
  bool get isScatter => type == 'scatter' || type == 'bubble';
  bool get isCandle => type == 'candlestick' || type == 'ohlc';

  /// Reads a chart from [props] (see the kit's README for the props).
  static ChartSpec fromProps(Map<String, dynamic> props, VizPalette p) {
    var type = '${props['type'] ?? props['kind'] ?? 'line'}'.toLowerCase();
    if (type == 'hbar') type = 'bar';
    var rows = asRows(props['data'] ?? props['rows'] ?? props['values']);
    final scalars =
        asList(props['data'] ?? props['values']).every((v) => v is! Map);
    String? x = props['x'] is String ? props['x'] as String : null;

    if (type == 'histogram') {
      final f = '${props['field'] ?? props['y'] ?? 'value'}';
      final values = [
        for (final r in rows)
          if (asNum(field(r, f)) != null) asNum(field(r, f))!.toDouble()
      ];
      rows =
          _bins(values, asInt(props['bins'], 0), looseStr(props['xFormat']));
      x = 'label';
      props = {
        ...props,
        'series': [
          {'field': 'count', 'label': props['label'] ?? appL10n.count}
        ]
      };
    }

    if (scalars && type != 'histogram') {
      rows = [
        for (var i = 0; i < rows.length; i++)
          {'label': '${i + 1}', 'value': rows[i]['value']}
      ];
      x ??= 'label';
    }
    final first = rows.isEmpty ? const <String, dynamic>{} : rows.first;
    x ??= const ['x', 'label', 'name', 'date', 'time', 'category', 'period']
        .firstWhere(first.containsKey,
            orElse: () => first.keys.firstWhere(
                (k) => asNum(first[k]) == null || first[k] is String,
                orElse: () => first.keys.isEmpty ? 'x' : first.keys.first));

    final ohlc = [
      '${props['open'] ?? 'open'}',
      '${props['high'] ?? 'high'}',
      '${props['low'] ?? 'low'}',
      '${props['close'] ?? 'close'}',
    ];
    final sizeField = props['size'] is String ? props['size'] as String : null;
    final series = <SeriesSpec>[];
    void add(Object? s) {
      if (series.length >= VizPalette.maxSeries) return;
      final m = s is Map ? asMap(s) : {'field': s};
      final f = '${m['field'] ?? m['key'] ?? m['y'] ?? m['value'] ?? ''}';
      if (f.isEmpty) return;
      final label = '${m['label'] ?? m['name'] ?? humanize(f)}';
      final color =
          p.parse(m['color'], index: series.length) ?? p.series(series.length);
      series.add(SeriesSpec(f, label, color));
    }

    final spec = props['series'] ?? props['y'];
    if (spec is List) {
      spec.forEach(add);
    } else if (spec != null) {
      add(spec);
    } else if (type != 'candlestick' && type != 'ohlc') {
      for (final k in first.keys) {
        if (k == x || k == sizeField || first[k] is bool) continue;
        if (first[k] is num ||
            (first[k] is String && asNum(first[k]) != null && k != 'label')) {
          add(k);
        }
      }
    }
    if (type == 'candlestick' || type == 'ohlc') {
      series
        ..clear()
        ..add(SeriesSpec(
            ohlc[3], '${props['label'] ?? 'Price'}', VizPalette.good));
    }

    return ChartSpec(
      type: type,
      rows: rows,
      xField: x,
      series: series,
      title: looseStr(props['title']),
      subtitle: looseStr(props['subtitle']),
      stacked: asBool(props['stacked']),
      horizontal: asBool(props['horizontal']) || props['type'] == 'hbar',
      smooth: asBool(props['smooth']),
      points: asBool(props['points']),
      zero: asBool(
          props['zero'], type == 'bar' || type == 'area' || type == 'column'),
      valueLabels: asBool(props['valueLabels']),
      legend: props['legend'] is bool ? props['legend'] as bool : null,
      xFormat: looseStr(props['xFormat']),
      yFormat: looseStr(props['yFormat'] ?? props['format']),
      xTitle: looseStr(props['xLabel']) ?? looseStr(props['xTitle']),
      yTitle: looseStr(props['yLabel']) ?? looseStr(props['yTitle']),
      min: asNum(props['min'])?.toDouble(),
      max: asNum(props['max'])?.toDouble(),
      height: asDouble(props['height'], 240).clamp(80, 1200),
      sizeField: sizeField,
      ohlc: ohlc,
    );
  }

  static List<Map<String, dynamic>> _bins(
      List<double> values, int bins, String? format) {
    if (values.isEmpty) return [];
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final n = bins > 0
        ? bins
        : math.max(1, math.min(30, math.sqrt(values.length).ceil()));
    final width = hi == lo ? 1.0 : (hi - lo) / n;
    final counts = List<int>.filled(n, 0);
    for (final v in values) {
      counts[math.min(n - 1, ((v - lo) / width).floor())]++;
    }
    return [
      for (var i = 0; i < n; i++)
        {
          'label':
              '${formatValue(lo + i * width, format)}–${formatValue(lo + (i + 1) * width, format)}',
          'count': counts[i],
        }
    ];
  }

  String xLabelAt(int i) => formatValue(field(rows[i], xField), xFormat);

  double? valueAt(int i, String f) => asNum(field(rows[i], f))?.toDouble();
}

String humanize(String field) {
  final s = field
      .replaceAll(RegExp(r'[_\-.]'), ' ')
      .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .trim();
  return s.isEmpty ? field : capitalized(s);
}
