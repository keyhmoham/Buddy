import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/features/chats/presentation/chat_page.dart';
import 'package:tooti/src/features/desk/data/desk_api.dart';
import 'package:tooti/src/features/desk/presentation/compact_desk.dart';
import 'package:tooti/src/features/workspace/presentation/workspace_library.dart';
import 'package:tooti/src/features/workspace/presentation/workspace_screen.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';
import 'package:tooti/src/shared/navigation/chat_parts.dart';

import '../../fake_tooti_service.dart';
import '../../support/fake_browser.dart';

/// The desk and the library of a chat are parts of its page: each has an
/// address, and the page stays while it goes from one to another.
void main() {
  const maya = '/chats/00000000000000010000000000000042';
  const atlas = '/chats/spaces/${FakeTootiService.atlasId}';

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> libraryTab(WidgetTester tester, String name) =>
      tap(tester, find.descendant(of: find.byType(LibraryPanel), matching: find.byTooltip(name)));

  /// By the button of the bar, or the menu that has it on a phone and in a direct chat.
  Future<void> openLibrary(WidgetTester tester) async {
    final row = find.text('Rooms and workspace'), button = find.byTooltip('Library');
    if (button.evaluate().isNotEmpty) return tap(tester, button);
    final menu = find.byTooltip('Chat options');
    await tap(tester, menu.evaluate().isEmpty ? find.byTooltip('Show menu') : menu);
    await tap(tester, row.evaluate().isEmpty ? find.text('Library') : row);
  }

  /// Every chat has a window on its desk.
  final withDesk = [
    deskApiProvider.overrideWithValue(
      DeskApi(
        (_, _, _, {timeout}) async => {
          'desktop': {
            'version': 1,
            'windows': [
              {'id': 'w1', 'tool': 't1', 'name': 't1', 'title': 'Plan', 'x': 16, 'y': 16, 'w': 460, 'h': 560, 'z': 1},
            ],
            'pins': <Object>[],
            'items': <Object>[],
          },
        },
      ),
    ),
  ];

  int shownTab(WidgetTester tester) => tester.widget<LibraryPanel>(find.byType(LibraryPanel)).tab;

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    testWidgets('$name: the library of a direct chat has an address, and each of its tabs', (tester) async {
      final browser = FakeBrowser(tester, address: maya, size: size);
      await browser.open();
      final page = tester.state(find.byType(ChatPage));
      await openLibrary(tester);
      expect(browser.address, '$maya/library/agents');
      await libraryTab(tester, 'Docs');
      expect(browser.address, '$maya/library/docs');
      expect(tester.state(find.byType(ChatPage)), same(page), reason: 'the chat under it stays');

      // Again at that address, as a reload.
      await tester.pumpWidget(const SizedBox());
      await browser.open();
      expect(browser.address, '$maya/library/docs');
      expect(shownTab(tester), libraryTabs.indexOf('docs'));

      // Closed beside it.
      await tester.tapAt(Offset(size.width - 4, size.height / 2));
      await tester.pumpAndSettle();
      expect(browser.address, maya);
      expect(find.byType(LibraryPanel), findsNothing);
    });

    testWidgets('$name: the library of a room', (tester) async {
      final browser = FakeBrowser(tester, address: '$atlas/a1', size: size);
      await browser.open();
      final page = tester.state(find.byType(WorkspaceScreen));
      await openLibrary(tester);
      expect(browser.address, '$atlas/a1/library/rooms');
      await libraryTab(tester, 'Files');
      expect(browser.address, '$atlas/a1/library/files');
      expect(tester.state(find.byType(WorkspaceScreen)), same(page));

      await tester.pumpWidget(const SizedBox());
      await browser.open();
      expect(shownTab(tester), libraryTabs.indexOf('files'));
    });
  }

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    testWidgets('$name: a page opened from the library, and back', (tester) async {
      final browser = FakeBrowser(tester, address: '$atlas/a1', size: size);
      await browser.open();
      await openLibrary(tester);
      await tap(tester, find.descendant(of: find.byType(LibraryPanel), matching: find.byTooltip('Room profile')).first);
      expect(browser.address, startsWith('/rooms/'));
      await browser.back();
      expect(browser.address, '$atlas/a1/library/rooms', reason: 'the library is still open under it');
      expect(find.byType(WorkspaceScreen), findsOneWidget);
      await browser.forward();
      expect(browser.address, startsWith('/rooms/'));
    });

    testWidgets('$name: a room picked in the library', (tester) async {
      final browser = FakeBrowser(tester, address: '$atlas/a1', size: size);
      await browser.open();
      await openLibrary(tester);
      await tap(tester, find.descendant(of: find.byType(LibraryPanel), matching: find.text('Ideas')));
      expect(browser.address, isNot(contains('library')));
      expect(browser.address, isNot('$atlas/a1'));
      expect(find.byType(LibraryPanel), findsNothing);
      await browser.back();
      expect(browser.address, '$atlas/a1');
    });
  }

  testWidgets('a link inside the app opens a part of the chat that is shown', (tester) async {
    final browser = FakeBrowser(tester, address: maya);
    await browser.open();
    final page = tester.state(find.byType(ChatPage));
    await browser.type('$maya/library/apps');
    expect(shownTab(tester), libraryTabs.indexOf('apps'));
    expect(tester.state(find.byType(ChatPage)), same(page));
    await browser.type(maya);
    expect(find.byType(LibraryPanel), findsNothing);
    expect(browser.address, maya);
  });

  testWidgets("the browser's back closes the library before it leaves the chat", (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open();
    await tap(tester, find.text('Maya Chen'));
    await openLibrary(tester);
    expect(browser.visited, ['/chats', '$maya/library/agents'], reason: 'a part of a page is not one to go back to');
    await browser.back();
    expect(find.byType(LibraryPanel), findsNothing);
    expect(browser.address, maya);
    expect(find.byType(ChatPage), findsOneWidget);
    await browser.back();
    expect(browser.address, '/chats');
    expect(find.byType(ChatPage), findsNothing);
  });

  testWidgets('a page opened over the library leaves the chat under it at its own address', (tester) async {
    final browser = FakeBrowser(tester, address: '$maya/library/files');
    await browser.open();
    await browser.type(AppPaths.person('00000000000000010000000000000042'));
    final over = browser.address;
    expect(over, startsWith('/people/'));
    await browser.back();
    expect(browser.address, isNot(over));
    expect(browser.address, startsWith(maya));
    expect(tester.takeException(), isNull);
  });

  group('a phone and a chat with something on its desk', () {
    testWidgets('a room opens on its desk; the chat has an address after it', (tester) async {
      final browser = FakeBrowser(tester, address: '$atlas/a1');
      await browser.open(overrides: withDesk);
      expect(browser.address, '$atlas/a1');
      expect(find.byType(CompactDesk).hitTestable(), findsOneWidget);
      await tap(tester, find.text('Chat').hitTestable());
      expect(browser.address, '$atlas/a1/chat');
      expect(find.byType(CompactDesk).hitTestable(), findsNothing);
      await tap(tester, find.text('Desk').hitTestable());
      expect(browser.address, '$atlas/a1/desk');

      await browser.type('$atlas/a1/chat');
      expect(find.byType(CompactDesk).hitTestable(), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await browser.open(overrides: withDesk);
      expect(browser.address, '$atlas/a1/chat');
      expect(find.byType(CompactDesk).hitTestable(), findsNothing);
    });

    testWidgets('a direct chat opens on the chat; the desk has an address after it', (tester) async {
      final browser = FakeBrowser(tester, address: maya);
      await browser.open(overrides: withDesk);
      expect(find.byType(CompactDesk).hitTestable(), findsNothing);
      await tap(tester, find.text('Desk').hitTestable());
      expect(browser.address, '$maya/desk');
      expect(find.byType(CompactDesk).hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await browser.open(overrides: withDesk);
      expect(browser.address, '$maya/desk');
      expect(find.byType(CompactDesk).hitTestable(), findsOneWidget);
      await tap(tester, find.text('Chat').hitTestable());
      expect(browser.address, maya);
    });
  });
}
