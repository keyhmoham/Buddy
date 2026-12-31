import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/router/not_found_page.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/chat_search_screen.dart';
import 'package:tooti/src/features/messengers/presentation/profile/person_profile.dart';
import 'package:tooti/src/features/workspace/presentation/workspace_library.dart';
import 'package:tooti/src/shared/music/music_player_page.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

import '../../fake_tooti_service.dart';
import '../../features/messengers/fakes.dart';
import '../../support/fake_browser.dart';

/// What opens over a page, each at an address of its own: from the page
/// itself, by a link, and through the browser's back and forward.
void main() {
  const dana = '/chats/telegram/chat1';

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  MessengerRepository messengers() {
    final repo = MessengerRepository(
      FakeMessengerApi()
        ..chatList = [chatOf()]
        ..messages['chat1'] = [msg(r'$1', 'Send me the invoice today')],
    );
    addTearDown(repo.dispose);
    return repo;
  }

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    group(name, () {
      testWidgets('the profile of a messenger chat, and back', (tester) async {
        final browser = FakeBrowser(tester, address: dana, size: size);
        await browser.open(messengers: messengers());
        final chat = tester.state(find.byType(BridgedRoomPage));
        await tap(tester, find.descendant(of: find.byType(BridgedRoomPage), matching: find.text('Dana')).last);
        expect(browser.address, '$dana/profile');
        expect(find.byType(PersonProfilePage), findsOneWidget);
        await browser.back();
        expect(browser.address, dana);
        expect(find.byType(PersonProfilePage), findsNothing);
        expect(tester.state(find.byType(BridgedRoomPage)), same(chat), reason: 'the chat under it stayed');
        await browser.forward();
        expect(browser.address, '$dana/profile');
        expect(find.byType(PersonProfilePage), findsOneWidget);
      });

      testWidgets('the search in a messenger chat, also after a reload', (tester) async {
        final browser = FakeBrowser(tester, address: dana, size: size);
        await browser.open(messengers: messengers());
        await tap(tester, find.byTooltip('Chat options'));
        await tap(tester, find.text('Search').last);
        expect(browser.address, '$dana/search');
        expect(find.byType(ChatSearchScreen), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await browser.open(messengers: messengers());
        expect(browser.address, '$dana/search');
        expect(find.byType(ChatSearchScreen), findsOneWidget);
        await browser.back();
        expect(browser.address, dana);
        expect(find.byType(BridgedRoomPage), findsOneWidget, reason: 'the chat is under it');
      });

      testWidgets('the library of a messenger chat', (tester) async {
        final browser = FakeBrowser(tester, address: '$dana/library/docs', size: size);
        await browser.open(messengers: messengers());
        expect(browser.address, '$dana/library/docs');
        expect(find.byType(LibraryPanel), findsOneWidget);
        await tester.tapAt(Offset(size.width - 4, size.height / 2));
        await tester.pumpAndSettle();
        expect(browser.address, dana);
        expect(find.byType(LibraryPanel), findsNothing);
        expect(find.byType(BridgedRoomPage), findsOneWidget);
      });

      testWidgets('the routines a link opens say which room they are of', (tester) async {
        const space = FakeTootiService.atlasId;
        final browser = FakeBrowser(
          tester,
          address: AppPaths.roomRoutines('a1', space: space),
          size: size,
        );
        await browser.open();
        expect(find.textContaining('general · 0'), findsOneWidget);
      });

      testWidgets('the player goes by itself when nothing plays', (tester) async {
        final browser = FakeBrowser(tester, address: AppPaths.musicPlayer, size: size);
        await browser.open();
        expect(find.byType(MusicPlayerPage), findsNothing);
        expect(find.byType(NotFoundPage), findsNothing);
        expect(browser.address, isNot(AppPaths.musicPlayer));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a new chat starts at an address over the chats', (tester) async {
    final browser = FakeBrowser(tester);
    await browser.open(messengers: messengers());
    await browser.type(AppPaths.newChat);
    expect(browser.address, AppPaths.newChat);
    await browser.back();
    expect(browser.address, '/chats');
  });
}
