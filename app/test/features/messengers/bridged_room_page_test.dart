import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/design/widgets/app_inputs.dart';
import 'package:tooti/src/design/widgets/skeleton.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';

import 'fakes.dart';
import 'themed.dart';

/// A network's chat is drawn by the same screen as a Decillion direct chat.
void main() {
  late FakeMessengerApi api;

  Future<MessengerRepository> open(
    WidgetTester tester, {
    BridgedCaps caps = const BridgedCaps(reply: true, edit: true, reaction: true, files: true, typing: true),
    void Function(FakeMessengerApi api)? before,
  }) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = FakeMessengerApi()
      ..chatList = [chatOf(caps: caps)]
      ..messages['chat1'] = [msg(r'$1', 'Send me the invoice today', ts: 1), msg(r'$2', 'Sure', ts: 2, me: true)];
    before?.call(api);
    final deps = fakeDeps(messenger: api);
    final repo = deps.messengers!;
    await repo.init();
    await tester.pumpWidget(
      deps.wrap(
        MaterialApp(
          home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'Telegram'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return repo;
  }

  testWidgets('no composer where the network says this person may not write; it stays when rights are unknown', (
    tester,
  ) async {
    var repo = await open(
      tester,
      caps: BridgedCaps.fromJson({'reply': true, 'files': true, 'no_send': true, 'no_send_why': 'readonly'}),
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Only admins can send messages here.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();

    repo = await open(
      tester,
      caps: BridgedCaps.fromJson({'reply': true, 'files': true, 'no_send': true, 'no_send_why': 'left'}),
    );
    expect(find.text('Join this chat to send messages.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();

    repo = await open(tester, caps: BridgedCaps.fromJson({'reply': true, 'files': true}));
    expect(find.byType(TextField), findsWidgets);
    expect(find.text('Only admins can send messages here.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  test('caps keep no-send false unless the node said so', () {
    expect(const BridgedCaps().noSend, isFalse);
    expect(BridgedCaps.fromJson(const {}).noSend, isFalse);
    final c = BridgedCaps.fromJson({'no_send': true, 'no_send_why': 'announce'});
    expect(c.noSend, isTrue);
    expect(c.noSendWhy, 'announce');
  });

  testWidgets('draws the chat with the Decillion chat screen', (tester) async {
    final repo = await open(tester);
    expect(find.byType(RoomChat), findsOneWidget);
    expect(find.textContaining('Send me the invoice today'), findsOneWidget);
    expect(find.textContaining('Sure'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('a chat with no messages says so instead of loading for good', (tester) async {
    final gate = Completer<void>();
    final repo = await open(
      tester,
      before: (a) => a
        ..messages['chat1'] = []
        ..historyGate = gate.future,
    );
    expect(find.byType(SkeletonMessages), findsOneWidget, reason: 'the first page is on its way');
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(SkeletonMessages), findsNothing);
    expect(find.text('No messages yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('messages that could not be read show why, stay so while other reads work, and can be asked again', (
    tester,
  ) async {
    final repo = await open(tester, before: (a) => a.historyError = 'Your phone did not answer');
    expect(find.byType(SkeletonMessages), findsNothing);
    expect(find.text('Your phone did not answer'), findsWidgets);
    // The chat list being read fine used to clear the error and put the loading placeholder back.
    await repo.refreshChats();
    await tester.pump();
    expect(find.byType(SkeletonMessages), findsNothing);
    api.historyError = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Send me the invoice today'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('older messages the network brings later appear in the open chat', (tester) async {
    final repo = await open(tester);
    api.messages['chat1'] = [msg(r'$0', 'From the phone', ts: 0), ...api.messages['chat1']!];
    repo.applyEvent(const GatewayEvent('history', chatId: 'chat1'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('From the phone'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('changing the drawer tab keeps the drawer open', (tester) async {
    final repo = await open(tester);
    tester.view.physicalSize = const Size(420, 900);
    await tester.pump();
    // The library is a row of the chat's one menu.
    await tester.tap(find.byIcon(AppIcons.more).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.folders).last);
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    final tabs = find.descendant(of: find.byType(Drawer), matching: find.byType(Tooltip));
    expect(tabs, findsWidgets);
    for (var i = 0; i < 3; i++) {
      await tester.tap(tabs.at(i));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget, reason: 'tab $i closed the drawer');
    }
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('a picture with no caption, and one with a caption, draw without errors', (tester) async {
    final repo = await open(tester);
    const photo = BridgedMedia(url: 'mxc://x/a', mime: 'image/jpeg', name: 'a.jpg', width: 800, height: 600);
    api.messages['chat1'] = [
      msg(r'$3', 'a.jpg', ts: 3, kind: 'image', media: photo),
      msg(r'$4', 'look at this', ts: 4, me: true, kind: 'image', media: photo),
      msg(r'$5', 'a.jpg', ts: 5, me: true, kind: 'image', media: photo),
    ];
    await repo.refreshChats();
    await repo.openChat('chat1');
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text("This part couldn't be shown"), findsNothing);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('what is typed goes to the network as written, and typing is told to the chat', (tester) async {
    final repo = await open(tester);
    await tester.enterText(find.byType(TextField).last, 'On it');
    await tester.pump();
    expect(api.typed, contains(('chat1', true)));
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    await tester.pump();
    expect(api.sent.map((s) => s.text), ['On it']);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('the message menu offers what the network can do, and a reaction reaches the network', (tester) async {
    final repo = await open(tester);
    await tester.longPress(find.textContaining('Send me the invoice today'));
    await tester.pumpAndSettle();
    expect(find.text('Reply'), findsOneWidget);
    expect(find.text('React'), findsOneWidget);
    expect(find.text('Hide for me'), findsNothing, reason: 'a network has no per-message hide');
    expect(find.text('Edit history'), findsNothing);
    await tester.tap(find.text('React'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('❤️'));
    await tester.pumpAndSettle();
    expect(api.reactions, [r'+❤️@$1']);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('a network without reactions or replies gets neither in the menu', (tester) async {
    final repo = await open(tester, caps: const BridgedCaps());
    await tester.longPress(find.textContaining('Send me the invoice today'));
    await tester.pumpAndSettle();
    expect(find.text('React'), findsNothing);
    expect(find.text('Reply'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('clearing a chat says what the network will do, asks, and says what happened', (tester) async {
    final repo = await open(tester);
    api.chatList = [
      const BridgedChat(
        id: 'chat1',
        platform: 'telegram',
        title: 'Dana',
        kind: 'dm',
        clearMode: 'empties',
        activityAt: 1,
        caps: BridgedCaps(reply: true),
      ),
    ];
    await repo.refreshChats();
    api.clearAnswer = ChatClearResult(chat: chatOf(activity: 0), scope: 'network');
    await tester.pump();
    await tester.tap(find.byTooltip('Chat options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear this chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Empties this chat on Telegram for you only'), findsOneWidget);
    await tester.tap(find.byType(AppConfirmCheck));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(api.cleared, ['chat1']);
    expect(find.text('Chat emptied on Telegram'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  testWidgets('a network that cannot clear this chat is not promised more than hiding it here', (tester) async {
    final repo = await open(tester);
    await tester.tap(find.byTooltip('Chat options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear this chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot clear this kind of chat'), findsOneWidget);
    await tester.tap(find.byType(AppConfirmCheck));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Hidden here only'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });
}
