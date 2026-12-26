import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../messengers/fakes.dart';
import '../messengers/themed.dart';
import 'package:buddy/src/features/chats/presentation/chat_list_tiles.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';

/// The Chats tab with thousands of chats: it must build only what is on screen, and one chat's
/// update must rebuild one row.
void main() {
  const total = 5000;

  BridgedChat chat(int i, {String? last, int? activity}) => BridgedChat(
    id: 'c$i',
    platform: 'telegram',
    title: 'Person $i',
    kind: 'dm',
    activityAt: activity ?? 2000000000000 - i * 1000,
    last: last == null ? null : msg('m$i', last, chat: 'c$i', ts: 1),
  );

  MessengerPlatform telegram() => const MessengerPlatform(
    id: 'telegram',
    name: 'Telegram',
    state: 'up',
    support: 'supported',
    logins: [MessengerLogin(id: 'l', name: 'me', state: 'CONNECTED')],
  );

  Future<AppDependencies> open(
    WidgetTester tester, {
    required bool glass,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [telegram()]
      ..chatList = [for (var i = 0; i < total; i++) chat(i, last: 'hello $i')];
    final deps = fakeDeps(messenger: api);
    await tester.pumpWidget(
      themedHost(
        themePacks.first,
        false,
        MessengerPanel(dependencies: deps, embedded: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    return deps;
  }

  testWidgets('thousands of chats: only the visible rows are built', (
    tester,
  ) async {
    debugChatTileBuilds = 0;
    await open(tester, glass: false);
    expect(find.text('Person 0'), findsOneWidget);
    // A screen of rows (plus a little cache extent), not 5000.
    expect(
      debugChatTileBuilds,
      lessThan(60),
      reason: 'built $debugChatTileBuilds rows',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'one chat changing rebuilds one row; typing and message events rebuild none',
    (tester) async {
      final deps = await open(tester, glass: false);
      final repo = deps.messengers!;

      debugChatTileBuilds = 0;
      repo.applyEvent(
        const GatewayEvent('typing', chatId: 'c1', typing: ['@x']),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(debugChatTileBuilds, 0, reason: 'nothing the list shows changed');
      // A message of a chat the list shows changes that one row (its preview and badge), no other.
      repo.applyEvent(
        GatewayEvent('message', message: msg('mx', 'hi', chat: 'c1', ts: 2)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(debugChatTileBuilds, lessThanOrEqualTo(2), reason: 'rebuilt $debugChatTileBuilds rows');
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c1')); // ends the line (and its timer)

      debugChatTileBuilds = 0;
      repo.applyEvent(
        GatewayEvent(
          'chat',
          chat: chat(
            1,
            last: 'a brand new line',
            activity: 2000000000000 - 1000,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('a brand new line'), findsOneWidget);
      expect(
        debugChatTileBuilds,
        lessThanOrEqualTo(2),
        reason: 'rebuilt $debugChatTileBuilds rows',
      );

      // A burst of events lands as one redraw, not one per event.
      debugChatTileBuilds = 0;
      for (var i = 0; i < 50; i++) {
        repo.applyEvent(
          GatewayEvent(
            'chat',
            chat: chat(
              i,
              last: 'burst $i',
              activity: 2000000000000 - i * 1000 + 500,
            ),
          ),
        );
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(debugChatTileBuilds, lessThan(60));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('searching 5000 chats narrows the list after a short pause', (
    tester,
  ) async {
    await open(tester, glass: false);
    await tester.enterText(find.byType(TextField).first, 'Person 4999');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 200));
    // The search box itself and the one matching row.
    expect(find.text('Person 4999'), findsNWidgets(2));
    expect(find.text('Person 4998'), findsNothing);
    expect(find.text('Person 0'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('scrolling far into the list builds rows lazily', (tester) async {
    await open(tester, glass: false);
    debugChatTileBuilds = 0;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -30000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // A fling passes over a few hundred rows at most; never the 5000.
    expect(debugChatTileBuilds, lessThan(1000));
    await tester.pumpWidget(const SizedBox());
  });
}
