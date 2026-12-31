import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

import '../../fake_tooti_service.dart';
import '../../support/fake_browser.dart';

/// Every tab of a page has an address: a link opens the page on it, and going
/// to another tab changes the address in place.
void main() {
  /// The bar that has a tab called [label].
  Finder barOf(String label) =>
      find.byWidgetPredicate((w) => w is SegmentedTabBar && w.labels.contains(label), description: 'a bar with $label');

  int shown(WidgetTester tester, String label) {
    final bar = tester.widget<SegmentedTabBar>(barOf(label).last);
    return bar.controller?.index ?? bar.selectedIndex!;
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    final tab = find.descendant(of: barOf(label).last, matching: find.text(label));
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    // Explore tells its address once the person pauses.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  // The page, one of its tabs, where that one stands, and its address.
  final tabs = <(String, String, int, String)>[
    (AppPaths.chats, 'Personal', 1, AppPaths.chatList('personal')),
    (AppPaths.chats, 'Rooms', 2, AppPaths.chatList('rooms')),
    (AppPaths.search(query: 'a'), 'People', 2, '/explore/people?q=a'),
    (AppPaths.store(), 'Apps', 2, '/store/apps'),
    (AppPaths.themeStudio(), 'Style', 2, '/themes/studio/style'),
    (AppPaths.myAgents(), 'Apps', 1, '/my-agents/apps'),
    (AppPaths.tasks(), 'Working', 1, '/tasks/working'),
    (AppPaths.notifications(), 'Invites', 1, '/notifications/invites'),
    (AppPaths.find(), 'Posts', 2, '/search/posts'),
    (AppPaths.find(space: FakeTootiService.atlasId), 'Media', 3, '/search/media?space=${FakeTootiService.atlasId}'),
  ];

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    group(name, () {
      for (final (page, label, at, address) in tabs) {
        testWidgets(address, (tester) async {
          final browser = FakeBrowser(tester, address: page, size: size);
          await browser.open(service: FakeTootiService());
          expect(shown(tester, label), 0);
          await tapTab(tester, label);
          expect(shown(tester, label), at);
          expect(browser.visited, [address], reason: 'in place');

          // The same address by a link.
          await tester.pumpWidget(const SizedBox());
          await browser.open(service: FakeTootiService());
          expect(shown(tester, label), at);
          expect(browser.visited, [address]);

          // And typed over the first tab.
          await browser.type(page);
          expect(shown(tester, label), 0);
          await browser.back();
          expect(shown(tester, label), at);
        });
      }
    });
  }
}
