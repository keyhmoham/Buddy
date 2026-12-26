import 'dart:math' as math;

import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/widgets/segmented_tab_bar.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';

void main() {
  Future<void> pump(WidgetTester tester, double screen, List<String> labels,
      {double? width}) async {
    tester.view.physicalSize = Size(screen, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedTabBar(
            width: width,
            labels: labels,
            icons: [for (final _ in labels) AppIcons.star],
            selectedIndex: 0,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  double pillWidth(WidgetTester tester) => tester
      .getSize(find
          .descendant(
              of: find.byType(SegmentedTabBar),
              matching: find.byType(Container))
          .first)
      .width;

  double overflow(WidgetTester tester) => tester
      .state<ScrollableState>(find.descendant(
          of: find.byType(SegmentedTabBar), matching: find.byType(Scrollable)))
      .position
      .maxScrollExtent;

  testWidgets('a few tabs shrink the bar to fit them, with nothing to scroll',
      (tester) async {
    await pump(tester, 1200, ['Overview', 'Transactions'], width: 900);
    expect(pillWidth(tester), lessThan(900));
    expect(overflow(tester), 0);
    // Every tab is fully inside the pill.
    final pill = tester.getRect(find
        .descendant(
            of: find.byType(SegmentedTabBar), matching: find.byType(Container))
        .first);
    for (final label in ['Overview', 'Transactions']) {
      final tab = tester.getRect(find.text(label));
      expect(
          pill.contains(tab.topLeft) && pill.contains(tab.bottomRight), isTrue,
          reason: label);
    }
  });

  testWidgets('tabs that do not fit fill the width and scroll', (tester) async {
    const labels = [
      'Invitations',
      'Messages',
      'Billing',
      'Payout',
      'Usage',
      'Profile',
      'Account',
    ];
    await pump(tester, 390, labels, width: 1000);
    expect(pillWidth(tester), 390 - 32);
    expect(overflow(tester), greaterThan(0));
  });

  // Caption widths differ between the selected (bold) and resting weights, so
  // a width worked out ahead of layout leaves a gap after the last tab.
  for (final direction in TextDirection.values) {
    testWidgets('the pill ends where its tabs end, ${direction.name}',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
        home: Scaffold(
          body: Directionality(
            textDirection: direction,
            child: const Center(
              child: SegmentedTabBar(
                width: 900,
                labels: ['All', 'Personal', 'Rooms', 'Messengers'],
                counts: [470, 0, 1, 469],
                selectedIndex: 3,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final pill = tester.getRect(find
          .descendant(
              of: find.byType(SegmentedTabBar),
              matching: find.byType(Container))
          .first);
      final tabs = [
        for (var i = 0; i < 4; i++) tester.getRect(find.byType(Tab).at(i)),
      ];
      final left = tabs.map((r) => r.left).reduce(math.min) - pill.left;
      final right = pill.right - tabs.map((r) => r.right).reduce(math.max);
      expect(left, closeTo(right, .5));
      expect(overflow(tester), 0);
    });
  }

  testWidgets('a pressed tab lights up in the shape of the indicator',
      (tester) async {
    await pump(tester, 1200, ['Overview', 'Transactions'], width: 900);
    final indicator =
        tester.widget<TabBar>(find.byType(TabBar)).indicator!
            as ShapeDecoration;
    expect(indicator.shape, isA<StadiumBorder>());
    final tabs = find.descendant(
        of: find.byType(TabBar), matching: find.byType(InkWell));
    expect(tabs, findsNWidgets(2));
    for (final ink in tester.widgetList<InkWell>(tabs)) {
      expect(ink.borderRadius!.topLeft.x, greaterThanOrEqualTo(16));
    }
  });
}
