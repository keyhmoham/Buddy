import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/shared/console/console_cards.dart';
import 'package:buddy/src/shared/console/console_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_buddy_service.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('cards side by side start and end on the same lines', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TestApp(FakeBuddyService()).wrap(
        MaterialApp(
          theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConsoleGrid(
                maxColumns: 2,
                minTileWidth: 340,
                children: [
                  ConsoleSection(
                    title: 'Volumes',
                    subtitle: 'modal storage',
                    child: const SizedBox(height: 160, child: Text('chart')),
                  ),
                  const ConsoleFigure(label: 'With no project', value: '25', hint: 'Left from deleted projects'),
                  ConsoleSection(title: 'Third', child: const Text('x')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final a = tester.getRect(find.text('chart'));
    final fig = tester.getRect(find.text('With no project'));
    // The figure's label stands where the chart card's content starts, and the third card's row ends with the first.
    expect(fig.top, greaterThan(a.top - 60));
    expect(tester.takeException(), isNull);
    final first = tester.getRect(find.byType(ConsoleSection).first);
    final figure = tester.getRect(find.byType(ConsoleFigure));
    expect(figure.bottom, closeTo(first.bottom, 0.5));
  });
}
