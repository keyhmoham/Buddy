import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/domain/models/bot.dart';
import 'package:buddy/src/features/themes/presentation/themes_store_screen.dart';
import 'package:buddy/src/features/store/presentation/market_screen.dart';
import 'package:buddy/src/design/widgets/segmented_tab_bar.dart';

import '../../fake_buddy_service.dart';

/// A tab of the Store by its name (a category chip can have the same one).
Finder _tab(String name) => find.descendant(
  of: find.byType(SegmentedTabBar),
  matching: find.text(name),
);

void main() {
  testWidgets('agents and apps can both be got', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarketScreen(
            dependencies: AppDependencies.withService(FakeBuddyService()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'a');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    // Words are looked for in both kinds at once.
    expect(find.text('AlphaBot'), findsWidgets);
    expect(find.text('Chart Studio'), findsWidgets);
    expect(find.text('Get'), findsNWidgets(2));

    await tester.tap(_tab('Agents'));
    await tester.pumpAndSettle();
    expect(find.text('AlphaBot'), findsWidgets);
    expect(find.text('Chart Studio'), findsNothing);
    expect(find.text('Get'), findsOneWidget);

    await tester.tap(_tab('Apps'));
    await tester.pumpAndSettle();

    expect(find.text('Chart Studio'), findsWidgets);
    expect(find.text('Get'), findsOneWidget);
  });

  testWidgets('browse layout fits phone and desktop', (tester) async {
    final service = _CatalogService();
    final deps = AppDependencies.withService(service);
    for (final size in [const Size(390, 844), const Size(1200, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarketScreen(dependencies: deps, tab: MarketTab.agents),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // One list of one kind of row: no banner, no charts, no refresh button.
      expect(find.byIcon(AppIcons.refreshCw), findsNothing);
      expect(find.text('Field Agent 0'), findsOneWidget);
      expect(find.text('Studio 0'), findsNothing);
      expect(find.text('Get'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThemesStoreScreen(dependencies: deps),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // One unified list: no "Included with Decillion" / "From the Store" split.
      expect(find.text('Included with Decillion'), findsNothing);
      expect(find.text('From the Store'), findsNothing);
      expect(find.text('Dusk Glass'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Kashi'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Kashi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('catalog rows fit a phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarketScreen(
            dependencies: AppDependencies.withService(_CatalogService()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.vertical,
      ),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(find.text('Get'), findsWidgets);
    await tester.tap(_tab('Apps'));
    await tester.pumpAndSettle();
    expect(find.text('Studio 0'), findsOneWidget);
    expect(find.text('Get'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add to lets you pick a workspace or a direct chat', (
    tester,
  ) async {
    final service = _CatalogService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarketScreen(
            dependencies: AppDependencies.withService(service),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get').first);
    await tester.pumpAndSettle();

    expect(find.text('Workspaces'), findsOneWidget);
    expect(find.text('Atlas Collective'), findsOneWidget);
    expect(find.text('Direct chats'), findsOneWidget);
    expect(find.text('Maya Chen'), findsOneWidget);

    await tester.tap(find.text('Atlas Collective'));
    await tester.pumpAndSettle();

    expect(service.installs, [('agent-0', FakeBuddyService.atlasId)]);
    expect(
      find.text('Field Agent 0 added to Atlas Collective'),
      findsOneWidget,
    );
  });
}

class _CatalogService extends FakeBuddyService {
  @override
  Future<List<MarketListing>> fetchMarket({
    String? type,
    String? query,
    int limit = 50,
    int offset = 0,
  }) async {
    final all = <MarketListing>[
      for (var i = 0; i < 12; i++)
        MarketListing(
          id: 'agent-$i',
          publisherId: 'p',
          botId: 'bot-$i',
          type: 'agent',
          name: 'Field Agent $i',
          description:
              'Keeps a running brief and coordinates work across the room.',
          category: i.isEven ? 'Productivity' : 'Research',
          installs: 40 + i * 12,
          price: i == 0 ? 0 : 80,
        ),
      for (var i = 0; i < 4; i++)
        MarketListing(
          id: 'app-$i',
          publisherId: 'p',
          botId: 'tool-$i',
          type: 'tool',
          name: 'Studio $i',
          description: 'A small app for the workspace.',
          category: 'Apps',
          installs: 10 + i,
        ),
      MarketListing(
        id: 'theme-1',
        publisherId: 'p',
        botId: 'theme-bot',
        type: 'theme',
        name: 'Dusk Glass',
        description: 'A quiet dark glass pack.',
        price: 0,
      ),
    ];
    final q = (query ?? '').toLowerCase();
    return [
      for (final listing in all)
        if ((type == null || type.isEmpty || listing.type == type) &&
            (q.isEmpty || listing.name.toLowerCase().contains(q)))
          listing,
    ].skip(offset).take(limit).toList();
  }
}
