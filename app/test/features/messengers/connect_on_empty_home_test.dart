
import 'package:buddy/src/domain/models/space.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import 'fakes.dart';
import 'themed.dart';
import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';

/// An account with nothing in it: no direct chat and no space but the Buddy home.
class _NewAccountService extends FakeBuddyService {
  @override
  Future<List<ChatSummary>> fetchChats({
    String kind = '',
    String query = '',
    bool includeSaved = false,
  }) async => const [];

  @override
  Future<List<Workspace>> fetchSpaces({int limit = 100, int offset = 0}) async =>
      const [Workspace(id: FakeBuddyService.homeId, ownerId: 'me', name: 'Buddy', home: true)];
}

void main() {
  MessengerPlatform platform({List<MessengerLogin> logins = const []}) =>
      MessengerPlatform(
        id: 'telegram',
        name: 'Telegram',
        state: 'up',
        support: 'supported',
        flows: const [LoginFlow(id: 'phone', name: 'Phone')],
        logins: logins,
      );

  Future<void> open(
    WidgetTester tester,
    FakeMessengerApi api, {
    bool noChats = true,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final deps = fakeDeps(
      messenger: api,
      svc: noChats ? _NewAccountService() : FakeBuddyService(),
    );
    await tester.pumpWidget(
      themedHost(
        themePacks.first,
        false,
        MessengerPanel(dependencies: deps, embedded: true),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  final connectHome = find.byKey(const ValueKey('connect-home'));

  testWidgets('no chat, no account: the messengers to connect replace the list, search and filters', (tester) async {
    await open(tester, FakeMessengerApi()..streaming = false..platformList = [platform()]);
    expect(connectHome, findsOneWidget);
    expect(find.text('Telegram'), findsWidgets);
    expect(find.byKey(const ValueKey('chat-filters')), findsNothing);
    expect(find.byKey(const ValueKey('network-badges')), findsNothing);
    expect(find.byType(TextField), findsNothing, reason: 'no search bar');
    expect(find.byKey(const ValueKey('connect-messengers')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a connected messenger brings the normal chats list back', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [
        platform(logins: const [MessengerLogin(id: 'l', name: 'me', state: 'CONNECTED')]),
      ];
    await open(tester, api);
    expect(connectHome, findsNothing);
    // With no chat of any kind there is nothing to filter: the tabs show once a kind of chat exists.
    expect(find.byKey(const ValueKey('chat-filters')), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an account that already has a chat keeps its list', (tester) async {
    await open(tester, FakeMessengerApi()..streaming = false..platformList = [platform()], noChats: false);
    expect(connectHome, findsNothing);
    expect(find.byKey(const ValueKey('chat-filters')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('messengers off on this node: the usual empty state, not the connect page', (tester) async {
    await open(tester, FakeMessengerApi()..streaming = false..isAvailable = false);
    expect(connectHome, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
