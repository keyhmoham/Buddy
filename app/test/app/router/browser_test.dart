import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/app_shell.dart';
import 'package:tooti/src/features/chats/presentation/chat_page.dart';
import 'package:tooti/src/features/feed/presentation/home_tab_bar.dart';
import 'package:tooti/src/features/workspace/presentation/workspace_screen.dart';

import '../../fake_tooti_service.dart';
import '../../support/fake_browser.dart';

void main() {
  const maya = '/chats/00000000000000010000000000000042';
  const atlas = '/chats/spaces/${FakeTootiService.atlasId}';

  Future<void> tab(WidgetTester tester, String name) async {
    final bar = find.byType(HomeTabBar).evaluate().isEmpty ? find.byType(AppRail) : find.byType(HomeTabBar);
    await tester.tap(find.descendant(of: bar, matching: find.text(name)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  testWidgets('the app starts at the first place of the window, and back does not run in circles', (tester) async {
    final phone = FakeBrowser(tester);
    await phone.open();
    expect(phone.visited, ['/chats']);
    await tester.pumpWidget(const SizedBox());
    final desktop = FakeBrowser(tester, size: FakeBrowser.desktop);
    await desktop.open();
    expect(desktop.visited, ['/explore']);
  });

  testWidgets('back and forward go through the chats a phone opened', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tap(tester, find.text('Maya Chen'));
    expect(browser.visited, ['/chats', maya]);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.byType(HomeTabBar), findsNothing);

    await browser.back();
    expect(browser.address, '/chats');
    expect(find.byType(ChatPage), findsNothing);
    expect(find.byType(HomeTabBar), findsOneWidget);

    await browser.forward();
    expect(browser.address, maya);
    expect(find.byType(ChatPage), findsOneWidget);
  });

  testWidgets('the arrow of a page goes back in the history, and does not add to it', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tap(tester, find.text('Maya Chen'));
    await tap(tester, find.byTooltip('Back'));
    expect(browser.visited, ['/chats']);
    expect(browser.ahead, 1);
    expect(find.byType(ChatPage), findsNothing);
    await browser.forward();
    expect(find.byType(ChatPage), findsOneWidget);
  });

  testWidgets('chats opened one after the other beside the list are each gone back to', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await tab(tester, 'Chats');
    await tap(tester, find.text('Maya Chen').first);
    await tap(tester, find.text('AlphaBot').first);
    expect(browser.visited, hasLength(4));
    expect(browser.visited.sublist(0, 3), ['/explore', '/chats', maya]);
    await browser.back();
    expect(browser.address, maya);
    expect(find.text('Message'), findsOneWidget);
    await browser.back();
    expect(browser.address, '/chats');
    expect(find.byType(ChatPage), findsNothing);
    await browser.back();
    expect(browser.address, '/explore');
  });

  testWidgets('back closes a menu before it leaves the page under it', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await tab(tester, 'Chats');
    await tap(tester, find.byTooltip('New'));
    expect(find.text('New chat'), findsOneWidget);
    await browser.back();
    expect(find.text('New chat'), findsNothing);
    expect(browser.address, '/chats');
    await browser.back();
    expect(browser.address, '/explore');
  });

  testWidgets('back closes a sheet that was opened on the very first page', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tap(tester, find.byTooltip('New'));
    expect(find.text('New chat'), findsOneWidget);
    await browser.back();
    expect(find.text('New chat'), findsNothing);
    expect(browser.visited, ['/chats']);
  });

  testWidgets('back closes the drawer of a room list and not its space', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tap(tester, find.text('Atlas Collective'));
    await tap(tester, find.text('general'));
    expect(browser.address, startsWith(atlas));
    final scaffold = tester.state<ScaffoldState>(
      find.descendant(of: find.byType(WorkspaceScreen), matching: find.byType(Scaffold)).first,
    );
    expect(scaffold.hasDrawer, isTrue);
    scaffold.openDrawer();
    await tester.pumpAndSettle();
    await browser.back();
    expect(scaffold.isDrawerOpen, isFalse);
    expect(browser.address, startsWith(atlas));
    await browser.back();
    expect(find.byType(WorkspaceScreen), findsNothing);
    expect(browser.address, '/chats');
  });

  testWidgets('a panel has its own address over the place it opened on', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await tap(tester, find.byTooltip('Notifications'));
    expect(browser.visited, ['/explore', '/notifications']);
    expect(find.text('Search or ask Tooti'), findsOneWidget, reason: 'the place stays under its panel');
    await browser.back();
    expect(browser.address, '/explore');
    expect(find.text('Invites'), findsNothing);
  });

  testWidgets('a reload shows the same page, and back still leads to the one before', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await tab(tester, 'Chats');
    await tap(tester, find.text('Maya Chen').first);
    await tester.pumpWidget(const SizedBox());
    await browser.open();
    expect(browser.address, maya);
    expect(find.byType(ChatPage), findsOneWidget);
    await browser.back();
    expect(browser.address, '/chats');
    expect(find.text('Maya Chen'), findsOneWidget);
    expect(find.byType(ChatPage), findsNothing);
  });

  testWidgets('an address typed over the running app is opened, and back returns', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await browser.type('/settings/appearance');
    expect(browser.address, '/settings/appearance');
    expect(find.byType(AppRail), findsOneWidget);
    await browser.back();
    expect(browser.address, '/explore');
  });

  testWidgets('the size of the window does not change the place', (tester) async {
    final browser = FakeBrowser(tester, address: maya);
    await browser.open();
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('Search chats'), findsNothing);
    for (final size in [FakeBrowser.desktop, FakeBrowser.tablet, FakeBrowser.phone]) {
      await browser.resize(size);
      expect(browser.visited, [maya], reason: '$size');
      expect(find.byType(ChatPage), findsOneWidget, reason: '$size');
      // Only a wide window has the room for the list beside it.
      expect(find.text('Search chats'), size == FakeBrowser.desktop ? findsOneWidget : findsNothing, reason: '$size');
    }
  });

  testWidgets('what was written in a chat stays when the window becomes wide', (tester) async {
    final browser = FakeBrowser(tester, address: maya);
    await browser.open();
    await tester.enterText(find.byType(TextField).last, 'A draft');
    await browser.resize(FakeBrowser.desktop);
    expect(find.text('A draft'), findsOneWidget);
  });

  testWidgets('the tabs of a phone have addresses, and back goes through them', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tab(tester, 'Explore');
    await tab(tester, 'You');
    expect(browser.visited, ['/chats', '/explore', '/settings']);
    await browser.back();
    expect(find.text('Search or ask Tooti'), findsOneWidget);
  });

  testWidgets('what is searched for is in the address, without a page in the history for every letter', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    for (final words in ['a', 'at', 'atlas']) {
      await tester.enterText(find.byKey(const ValueKey('explore-search-field')), words);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    expect(browser.visited, ['/explore?q=atlas']);
    await tester.pumpWidget(const SizedBox());
    await browser.open();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('explore-search-field')),
              matching: find.byType(EditableText),
              matchRoot: true,
            ),
          )
          .controller
          .text,
      'atlas',
    );
  });

  testWidgets('a tab of the store changes its address in place', (tester) async {
    final browser = FakeBrowser(tester, address: '/store', size: FakeBrowser.desktop);
    await browser.open();
    await tap(tester, find.text('Agents').last);
    expect(browser.visited, ['/store?tab=agents']);
  });

  testWidgets('the rail leads back to where the person left each part', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    await browser.open();
    await tab(tester, 'Chats');
    await tap(tester, find.text('Maya Chen').first);
    await tab(tester, 'You');
    await tab(tester, 'Chats');
    expect(browser.address, maya);
    expect(find.byType(ChatPage), findsOneWidget);
  });
}
