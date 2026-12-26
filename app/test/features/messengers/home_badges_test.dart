import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';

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

  Finder chip(String name) => find.descendant(
        of: find.byKey(const ValueKey('network-badges')),
        matching: find.text(name),
      );

  Future<void> openMessengers(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('chat-filters')),
        matching: find.textContaining('Messengers', findRichText: true),
      ).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  BridgedChat on(String id, String platform, String title) => BridgedChat(
        id: id,
        platform: platform,
        title: title,
        kind: 'dm',
        activityAt: DateTime(2026, 3, 5).millisecondsSinceEpoch,
      );

  testWidgets('the Messengers tab offers each connected messenger that has chats; others are hidden', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [up('telegram', 'Telegram'), up('signal', 'Signal'), up('discord', 'Discord')]
      ..chatList = [
        on('dana', 'telegram', 'Dana Whitfield'),
        on('noor', 'discord', 'Noor'),
        // Chat on a network that is not connected: no chip.
        on('family', 'whatsapp', 'Family'),
      ];
    await open(tester, api);
    expect(find.byKey(const ValueKey('network-badges')), findsNothing, reason: 'only under Messengers');
    await openMessengers(tester);
    expect(chip('All'), findsOneWidget);
    expect(chip('Telegram'), findsOneWidget);
    expect(chip('Discord'), findsOneWidget);
    expect(chip('Signal'), findsNothing, reason: 'connected but no chats');
    expect(chip('WhatsApp'), findsNothing, reason: 'has a chat but is not connected');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a chip narrows the list to that messenger; All restores it', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [up('telegram', 'Telegram'), up('discord', 'Discord')]
      ..chatList = [on('dana', 'telegram', 'Dana Whitfield'), on('noor', 'discord', 'Noor')];
    await open(tester, api);
    expect(find.text('Maya Chen'), findsOneWidget);
    await openMessengers(tester);
    expect(find.text('Maya Chen'), findsNothing);
    await tester.tap(chip('Telegram'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dana Whitfield'), findsOneWidget);
    expect(find.text('Noor'), findsNothing);
    await tester.tap(chip('All'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dana Whitfield'), findsOneWidget);
    expect(find.text('Noor'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('one messenger needs no chips', (tester) async {
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [up('telegram', 'Telegram')]
      ..chatList = [on('dana', 'telegram', 'Dana Whitfield')];
    await open(tester, api);
    await openMessengers(tester);
    expect(find.text('Dana Whitfield'), findsOneWidget);
    expect(find.byKey(const ValueKey('network-badges')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
