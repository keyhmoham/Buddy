// Chart payloads an agent might send, odd ones included. None may throw; a payload
// that cannot be drawn shows a note instead of a crashed (grey) widget.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/shared/agui/agui.dart';

Widget _host(Map<String, dynamic> chartProps, {double? width = 300}) {
  final surface = AgUiSurface(root: {'c': 'Chart', 'p': chartProps});
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: AgUiSurfaceView(surface: surface, messageId: 'm'),
        ),
      ),
    ),
  );
}

final _xy = [
  {'x': 'Jan', 'y': 3.0},
  {'x': 'Feb', 'y': 9.0},
  {'x': 'Mar', 'y': 5.0},
];
final _rows = [
  {'label': 'Jan', 'value': 3, 'b': 4},
  {'label': 'Feb', 'value': 9, 'b': 2},
  {'label': 'Mar', 'value': 5, 'b': 7},
];

void main() {
  final variants = <String, Map<String, dynamic>>{
    'ui_present bar': {'type': 'bar', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present line': {'type': 'line', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present area': {'type': 'area', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present column': {'type': 'column', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present pie': {'type': 'pie', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present donut': {'type': 'donut', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present scatter': {'type': 'scatter', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present hbar': {'type': 'hbar', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present radar': {'type': 'radar', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present funnel': {'type': 'funnel', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present treemap': {'type': 'treemap', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present gauge': {'type': 'gauge', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present sparkline': {'type': 'sparkline', 'data': _xy, 'x': 'x', 'y': 'y'},
    'ui_present one pt': {
      'type': 'line',
      'data': [
        {'x': 'a', 'y': 1.0},
      ],
      'x': 'x',
      'y': 'y',
    },
    'chartjs': {
      'type': 'bar',
      'data': {
        'labels': ['a', 'b'],
        'datasets': [
          {
            'label': 'x',
            'data': [1, 2],
          },
        ],
      },
    },
    'chartjs line': {
      'type': 'line',
      'data': {
        'labels': ['a', 'b'],
        'datasets': [
          {
            'label': 'x',
            'data': [1, 2],
          },
        ],
      },
    },
    'echarts': {
      'type': 'bar',
      'xAxis': {
        'data': ['a', 'b'],
      },
      'series': [
        {
          'type': 'bar',
          'data': [1, 2],
        },
      ],
    },
    'series name data': {
      'type': 'line',
      'categories': ['a', 'b'],
      'series': [
        {
          'name': 's',
          'data': [1, 2],
        },
      ],
    },
    'series values': {
      'type': 'bar',
      'series': [
        {
          'name': 's',
          'values': [1, 2],
        },
      ],
    },
    'data obj arrays': {
      'type': 'bar',
      'data': {
        'x': ['a', 'b'],
        'y': [1, 2],
      },
    },
    'data nested list': {
      'type': 'line',
      'data': [
        [1, 2],
        [2, 3],
      ],
    },
    'data strings': {
      'type': 'bar',
      'data': ['a', 'b'],
    },
    'data null': {'type': 'bar', 'data': null},
    'data num': {'type': 'bar', 'data': 5},
    'y list of strings': {
      'type': 'bar',
      'data': _rows,
      'y': ['value', 'b'],
      'x': 'label',
    },
    'y missing field': {'type': 'bar', 'data': _rows, 'y': 'nope', 'x': 'label'},
    'x missing': {'type': 'bar', 'data': _rows, 'x': 'nope'},
    'colors': {
      'type': 'bar',
      'data': _rows,
      'colors': ['#f00', 'blue'],
      'series': [
        {'field': 'value', 'color': 'red'},
        {'field': 'b', 'color': 5},
      ],
    },
    'min>max': {'type': 'bar', 'data': _rows, 'min': 10, 'max': 1},
    'min=max': {'type': 'bar', 'data': _rows, 'min': 5, 'max': 5},
    'height tiny': {'type': 'bar', 'data': _rows, 'height': 1},
    'height neg': {'type': 'bar', 'data': _rows, 'height': -5},
    'neg values': {
      'type': 'bar',
      'data': [
        {'label': 'a', 'value': -3},
        {'label': 'b', 'value': -9},
      ],
    },
    'many pts': {
      'type': 'line',
      'data': [
        for (var i = 0; i < 2000; i++) {'label': 'p$i', 'value': i * 1.5},
      ],
    },
    'long labels': {
      'type': 'bar',
      'data': [
        for (var i = 0; i < 12; i++) {'label': 'A very long category label number $i here', 'value': i},
      ],
    },
    'dates': {
      'type': 'line',
      'data': [
        {'date': '2026-01-01', 'v': 1},
        {'date': '2026-02-01', 'v': 3},
        {'date': 'bad', 'v': 2},
      ],
    },
    'bool vals': {
      'type': 'bar',
      'data': [
        {'label': 'a', 'value': true},
      ],
    },
    'pie neg': {
      'type': 'pie',
      'data': [
        {'label': 'a', 'value': -3},
        {'label': 'b', 'value': 0},
      ],
    },
    'pie zero': {
      'type': 'pie',
      'data': [
        {'label': 'a', 'value': 0},
      ],
    },
    'format': {'type': 'bar', 'data': _rows, 'yFormat': 'currency', 'xFormat': 'date'},
    'points': {
      'points': [
        for (final r in _rows) {'label': r['label'], 'value': r['value']},
      ],
    },
    'bar data': {'type': 'bar', 'data': _rows},
    'line data': {
      'type': 'line',
      'data': _rows,
      'x': 'label',
      'series': ['value', 'b'],
    },
    'area stacked': {'type': 'area', 'stacked': true, 'data': _rows},
    'pie': {'type': 'pie', 'data': _rows},
    'donut': {'type': 'donut', 'data': _rows},
    'scatter': {
      'type': 'scatter',
      'data': [
        {'x': 1, 'y': 2},
        {'x': 2, 'y': 5},
      ],
    },
    'scalars': {
      'type': 'line',
      'data': [1, 2, 3, 4],
    },
    'string numbers': {
      'type': 'bar',
      'data': [
        {'label': 'a', 'value': '1'},
        {'label': 'b', 'value': '2.5'},
      ],
    },
    'labels+values arrays': {
      'type': 'bar',
      'labels': ['a', 'b'],
      'values': [1, 2],
    },
    'series with data lists': {
      'type': 'line',
      'labels': ['a', 'b', 'c'],
      'series': [
        {
          'name': 'S1',
          'data': [1, 2, 3],
        },
      ],
    },
    'x/y arrays': {
      'type': 'line',
      'x': ['a', 'b'],
      'y': [1, 2],
    },
    'empty': {'type': 'bar', 'data': <dynamic>[]},
    'null values': {
      'type': 'bar',
      'data': [
        {'label': 'a', 'value': null},
        {'label': 'b', 'value': 2},
      ],
    },
    'single point': {
      'type': 'line',
      'data': [
        {'label': 'a', 'value': 1},
      ],
    },
    'all same': {
      'type': 'line',
      'data': [
        {'label': 'a', 'value': 5},
        {'label': 'b', 'value': 5},
      ],
    },
    'height string': {'type': 'bar', 'data': _rows, 'height': '300'},
    'height null': {'type': 'bar', 'data': _rows, 'height': null},
    'data is map': {
      'type': 'bar',
      'data': {'a': 1, 'b': 2},
    },
    'huge': {
      'type': 'bar',
      'data': [
        {'label': 'a', 'value': 1e300},
        {'label': 'b', 'value': -1e300},
      ],
    },
    'nan': {
      'type': 'line',
      'data': [
        {'label': 'a', 'value': double.nan},
        {'label': 'b', 'value': 1},
      ],
    },
    'horizontal': {'type': 'bar', 'horizontal': true, 'data': _rows},
    'histogram': {
      'type': 'histogram',
      'data': [1, 2, 2, 3, 3, 3],
    },
    'candle': {
      'type': 'candlestick',
      'data': [
        {'x': 'a', 'open': 1, 'high': 3, 'low': 0, 'close': 2},
      ],
    },
    'radar': {'type': 'radar', 'data': _rows},
    'unknown type': {'type': 'wat', 'data': _rows},
    'string series': {'type': 'bar', 'data': _rows, 'series': 'value'},
    'nested chart/spec': {
      'spec': {'type': 'bar', 'data': _rows},
    },
  };

  for (final e in variants.entries) {
    testWidgets('chart: ${e.key}', (tester) async {
      await tester.pumpWidget(_host(e.value));
      await tester.pump();
      final err = tester.takeException();
      expect(err, isNull, reason: '${e.key}: $err');
    });
  }

  testWidgets('chart in unbounded width', (tester) async {
    await tester.pumpWidget(_host({'type': 'bar', 'data': _rows}, width: null));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
