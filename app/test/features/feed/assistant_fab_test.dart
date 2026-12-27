import 'package:buddy/src/design/customization/feature_slots.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/features/feed/presentation/home_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the assistant is a round button beside the tab pill', (tester) async {
    var opened = 0;
    String? selected;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: HomeTabBar(
                selectedSlot: FeatureSlots.homeChats,
                onSelect: (slot) => selected = slot,
                onOpenAssistant: () => opened++,
              ),
            ),
          ),
        ),
      ),
    );
    final fab = find.byKey(const ValueKey('assistant-fab'));
    expect(fab, findsOneWidget);
    // No Assistant tab in the pill.
    expect(find.text('Assistant'), findsNothing);
    expect(find.text('Chats'), findsOneWidget);
    // It sits to the side of the pill, round.
    final box = tester.getRect(fab);
    expect(box.width, box.height);
    expect(box.left, greaterThan(tester.getRect(find.text('You')).right));

    await tester.tap(fab);
    expect(opened, 1);
    await tester.tap(find.text('Explore'));
    expect(selected, FeatureSlots.homeExplore);
  });
}
