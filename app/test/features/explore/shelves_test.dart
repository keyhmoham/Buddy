import 'package:buddy/src/app_dependencies.dart';
import 'package:buddy/src/data/models/bot.dart';
import 'package:buddy/src/features/explore/explore_shelves.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';

void main() {
  Future<void> pumpShelves(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExploreShelves(
              dependencies: AppDependencies.withService(_Catalog()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Deferred libraries load on the real clock, not the test's fake one.
  Future<void> openPage(WidgetTester tester, Finder link) async {
    await tester.tap(link);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Finder appBarTitle(String text) =>
      find.descendant(of: find.bySubtype<AppBar>(), matching: find.text(text));

  testWidgets('each shelf link opens a page of its own, never the old Store', (
    tester,
  ) async {
    await pumpShelves(tester);
    expect(find.text('Decillion Store'), findsNothing);
    // No horizontal bots row: agents and apps have their own shelves.
    expect(find.text('My bots'), findsNothing);
    expect(find.text('Library ›'), findsNothing);

    // The See all links lead to Agents, Apps and Themes in that order.
    final seeAll = find.text('See all ›');
    expect(seeAll, findsNWidgets(3));
    await openPage(tester, seeAll.at(0));
    expect(appBarTitle('Agents'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // My bots is one tap away from the market pages.
    await tester.tap(find.byTooltip('My bots'));
    await tester.pumpAndSettle();
    expect(appBarTitle('My bots'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openPage(tester, seeAll.at(1));
    expect(appBarTitle('Apps'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openPage(tester, seeAll.at(2));
    expect(appBarTitle('Themes'), findsOneWidget);
    expect(find.text('Included with Decillion'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// A market with an agent and an app on it, so every shelf shows.
class _Catalog extends FakeBuddyService {
  @override
  Future<List<MarketListing>> fetchMarket({
    String? type,
    String? query,
    int limit = 50,
    int offset = 0,
  }) async => [
    if (type == 'agent' || type == null)
      const MarketListing(
        id: 'agent-1',
        publisherId: 'p',
        botId: 'bot-1',
        type: 'agent',
        name: 'Field Agent',
        description: 'Coordinates work across the room.',
      ),
    if (type == 'tool' || type == null)
      const MarketListing(
        id: 'app-1',
        publisherId: 'p',
        botId: 'tool-1',
        type: 'tool',
        name: 'Studio',
        description: 'A small app for the workspace.',
      ),
  ];
}
