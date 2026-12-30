// Charts written in markdown (:::chart and fenced blocks), including numbers that parse but cannot be drawn.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/shared/rich_text/rich_post_content.dart';

void main() {
  final bodies = <String, String>{
    'directive': ':::chart {"type":"bar","labels":["A","B"],"values":[1,2]}',
    'line': ':::chart {"type":"line","labels":["A","B"],"values":[1,2]}',
    'line one': ':::chart {"type":"line","values":[1]}',
    'nan str': ':::chart {"type":"bar","labels":["A"],"values":["NaN"]}',
    'inf str': ':::chart {"type":"bar","labels":["A","B"],"values":["Infinity", 2]}',
    'inf line': ':::chart {"type":"line","values":["Infinity", 2]}',
    'huge': ':::chart {"type":"bar","values":[1e308, -1e308]}',
    'fence': '```chart\nA: 1\nB: 2\n```',
    'fence nan': '```chart\nA: NaN\nB: 2\n```',
    'fence line': '```line\nA: 1\nB: 2\nC: 3\n```',
    'fence spark': '```spark\n1 2 3 4\n```',
    'bad json': ':::chart {oops',
    'points': ':::chart {"points":[{"label":"a","value":1},{"label":"b","y":"2"}]}',
  };
  for (final w in [300.0, 20.0, 1000.0]) {
    for (final e in bodies.entries) {
      testWidgets('md ${e.key} @$w', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: w,
                  child: SingleChildScrollView(child: RichPostContent(e.value)),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
