import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/widgets/page_parts.dart';
import 'package:buddy/src/design/widgets/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/messengers/themed.dart';
import 'package:buddy/src/design/widgets/app_sheet.dart';
import 'package:buddy/src/design/widgets/row_parts.dart';

/// In the app's own design only what floats over a scrolling page is glass:
/// cards, buttons, switches and sheets are plain fills.
void main() {
  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: cards, buttons and sheets blur nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        themedHost(
          DefaultThemePacks.sky,
          dark,
          Scaffold(
            body: Builder(
              builder: (context) => ListView(
                children: [
                  ListCard(
                    children: [
                      AppRow(title: 'Row', onTap: () {}),
                      Switch(value: true, onChanged: (_) {}),
                    ],
                  ),
                  const GlassSurface(child: Text('Surface')),
                  FilledButton(
                    onPressed: () => showAppSheet<void>(
                      context,
                      const SizedBox(height: 200, child: Text('In the sheet')),
                    ),
                    child: const Text('Open'),
                  ),
                  OutlinedButton(onPressed: () {}, child: const Text('Out')),
                  RoundAction(
                    icon: AppIcons.plus,
                    tooltip: 'Add',
                    primary: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('In the sheet'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
