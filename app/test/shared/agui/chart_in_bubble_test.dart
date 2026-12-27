// A chart card in the places a chat puts one: it must draw without an exception.
import 'dart:convert';

import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/features/messengers/presentation/agent_reply.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _reply(Object root) => 'Here you go\n\n```agui\n${jsonEncode({'layout': 'chat', 'root': root})}\n```\n';

final _chart = {
  'c': 'Chart',
  'p': {
    'title': 'Sales',
    'type': 'bar',
    'data': [
      {'label': 'Jan', 'value': 3},
      {'label': 'Feb', 'value': 9},
    ],
  },
};

void main() {
  final roots = <String, Object>{
    'bare': _chart,
    'column': {
      'c': 'Column',
      'children': [_chart],
    },
    'row of charts': {
      'c': 'Row',
      'children': [_chart, _chart],
    },
    'card': {
      'c': 'Card',
      'p': {'title': 'T'},
      'children': [_chart],
    },
    'section': {
      'c': 'Section',
      'p': {'title': 'T'},
      'children': [_chart],
    },
    'type key': {'type': 'Chart', 'props': _chart['p']},
    'stat + chart': {
      'c': 'Column',
      'children': [
        {
          'c': 'Stat',
          'p': {'label': 'a', 'value': 1},
        },
        _chart,
      ],
    },
  };
  final wrappers = <String, Widget Function(Widget)>{
    'plain': (c) => c,
    'app dark': (c) => Theme(data: AppTheme.dark, child: c),
    'app light': (c) => Theme(data: AppTheme.light, child: c),
    'rtl': (c) => Directionality(textDirection: TextDirection.rtl, child: c),
    'dark': (c) => Theme(data: ThemeData.dark(), child: c),
    'room bubble': (c) => Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Container(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [c]),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    ),
    'room bubble end': (c) => Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [c]),
          ),
        ),
      ],
    ),
    'wide screen': (c) => SizedBox(
      width: 1200,
      child: Row(
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(children: [c]),
            ),
          ),
        ],
      ),
    ),
    'bubble': (c) => Container(
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [c]),
    ),
    'selectionarea': (c) => SelectionArea(child: c),
    'row flexible': (c) => Row(children: [Flexible(child: c)]),
    'listview': (c) => ListView(children: [c]),
    'sliver reversed': (c) => ListView(reverse: true, children: [c]),
  };
  for (final r in roots.entries) {
    for (final w in wrappers.entries) {
      testWidgets('${r.key} in ${w.key}', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: w.value(AgentReplyView(reply: _reply(r.value), id: 'x')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        final e = tester.takeException();
        expect(e, isNull, reason: '$e');
      });
    }
  }
}
