// A chart card the agent sends (ui_present: {c: Chart, p: {type, data, x, y}})
// must draw in every locale. In Persian it used to look its builder up by the
// translated word for "chart" and fell back to "This part couldn't be shown".
import 'package:buddy/src/agui/agui.dart';
import 'package:buddy/src/core/l10n/l10n.dart';
import 'package:buddy/src/features/tools/ui_kit/kit.dart';
import 'package:buddy/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// ~30 daily points with ISO date labels, as the CoinGecko answer in chat.
final _daily = [
  for (var i = 0; i < 30; i++)
    {
      'x': DateTime.utc(2026, 11, 16).add(Duration(days: i)).toIso8601String().substring(0, 10),
      'y': 63000 - i * 640 + (i.isEven ? 900 : -700),
    },
];

Widget _host(Map<String, dynamic> root, Locale locale) => MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 330,
            child: AgUiSurfaceView(
                surface: AgUiSurface(root: root, title: 'Bitcoin in USD'), messageId: 'm'),
          ),
        ),
      ),
    );

void main() {
  final shapes = <String, Map<String, dynamic>>{
    'Chart node': {
      'c': 'Chart',
      'p': {'type': 'line', 'data': _daily, 'x': 'x', 'y': 'y', 'title': 'Bitcoin in USD'},
    },
    'Chart in Column': {
      'c': 'Column',
      'children': [
        {'c': 'Chart', 'p': {'type': 'line', 'data': _daily, 'x': 'x', 'y': 'y'}},
        {'c': 'Callout', 'p': {'text': 'down 30%'}},
      ],
    },
    'points label/value': {
      'c': 'Chart',
      'p': {
        'points': [for (final d in _daily) {'label': d['x'], 'value': d['y']}],
        'type': 'line',
      },
    },
  };
  for (final locale in const [Locale('en'), Locale('fa')]) {
    for (final e in shapes.entries) {
      testWidgets('${e.key} draws in $locale', (tester) async {
        AppLocales.current =
            locale.languageCode == 'fa' ? AppLocales.persian : AppLocales.english;
        addTearDown(() => AppLocales.current = AppLocales.english);
        await tester.pumpWidget(_host(e.value, locale));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(CartesianChart), findsOneWidget);
        expect(find.text("This part couldn't be shown"), findsNothing);
      });
    }
  }
}
