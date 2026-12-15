import 'package:buddy/src/data/models/messenger.dart';
import 'package:buddy/src/features/messenger/presentation/messenger_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';

void main() {
  MessengerPlatform up(String id, String name) => MessengerPlatform(
        id: id,
        name: name,
        state: 'up',
        support: 'supported',
        logins: const [MessengerLogin(id: 'l', name: 'me', state: 'CONNECTED')],
      );

  Future<void> open(WidgetTester tester, FakeMessengerApi api) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(themedHost(themePacks.first, false, MessengerPanel(dependencies: fakeDeps(messenger: api), embedded: true)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder badge(String id) => find.byKey(ValueKey('network-badge-$id'));

  testWidgets('badges: Decillion plus each connected messenger that has chats; others are hidden', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [up('telegram', 'Telegram'), up('signal', 'Signal')]
      ..chatList = [
        BridgedChat(id: 'dana', platform: 'telegram', title: 'Dana Whitfield', kind: 'dm', activityAt: DateTime(2026, 3, 5).millisecondsSinceEpoch),
        // Chat on a network that is not connected: no badge.
        BridgedChat(id: 'family', platform: 'whatsapp', title: 'Family', kind: 'group', activityAt: DateTime(2026, 3, 4).millisecondsSinceEpoch),
      ];
    await open(tester, api);
    expect(badge('decillion'), findsOneWidget);
    expect(badge('telegram'), findsOneWidget);
    expect(badge('signal'), findsNothing, reason: 'connected but no chats');
    expect(badge('whatsapp'), findsNothing, reason: 'has a chat but is not connected');
    final first = tester.getTopLeft(badge('decillion'));
    final second = tester.getTopLeft(badge('telegram'));
    expect(first.dx < second.dx || first.dy < second.dy, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a badge narrows the list to that messenger; tapping again restores it', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [up('telegram', 'Telegram')]
      ..chatList = [BridgedChat(id: 'dana', platform: 'telegram', title: 'Dana Whitfield', kind: 'dm', activityAt: DateTime(2026, 3, 5).millisecondsSinceEpoch)];
    await open(tester, api);
    expect(find.text('Maya Chen'), findsOneWidget);
    await tester.tap(badge('telegram'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dana Whitfield'), findsOneWidget);
    expect(find.text('Maya Chen'), findsNothing);
    await tester.tap(badge('decillion'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dana Whitfield'), findsNothing);
    expect(find.text('Maya Chen'), findsOneWidget);
    await tester.tap(badge('decillion'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dana Whitfield'), findsOneWidget);
    expect(find.text('Maya Chen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without a messenger chat there is no badge row at all', (tester) async {
    await open(tester, FakeMessengerApi()..streaming = false);
    expect(find.byKey(const ValueKey('network-badges')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
