import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';

BridgedMessage withButtons(
  String id,
  String text, {
  List<List<BridgedButton>> buttons = const [],
  BridgedKeyboard? keyboard,
  int ts = 1,
  bool me = false,
}) => BridgedMessage(
  id: id,
  chatId: 'chat1',
  sender: BridgedSender(id: me ? '@me' : '@bot', name: me ? 'Me' : 'HelperBot', me: me),
  kind: 'text',
  body: text,
  ts: ts,
  buttons: buttons,
  keyboard: keyboard,
);

const telegramCaps = BridgedCaps(reply: true, buttons: true, replyKeyboard: true, botCommands: true, webApp: true);

void main() {
  test('buttons, keyboards, bot info and the capability flags are read from the node', () {
    final m = BridgedMessage.fromJson({
      'id': '1',
      'chat_id': 'c',
      'sender': {'id': 'u1', 'name': 'Bot'},
      'kind': 'text',
      'body': 'Pick',
      'ts': 5,
      'buttons': [
        [
          {'id': 'i0.0', 'text': 'Yes', 'kind': 'callback', 'style': 'success'},
          {'id': 'i0.1', 'text': 'Docs', 'kind': 'url', 'url': 'https://example.org'},
        ],
        [
          {'id': 'i1.0', 'text': 'Pay', 'kind': 'buy'},
        ],
      ],
      'keyboard': {
        'rows': [
          [
            {'id': 'k0.0', 'text': 'One', 'kind': 'text'},
          ],
        ],
        'one_time': true,
        'placeholder': 'Type…',
      },
    });
    expect(m.buttons.length, 2);
    expect(m.buttons[0][0].style, 'success');
    expect(m.buttons[0][0].actionable, isTrue);
    expect(m.buttons[1][0].actionable, isFalse, reason: 'a payment is not something the app can do yet');
    expect(m.keyboard!.oneTime, isTrue);
    expect(m.keyboard!.rows.single.single.text, 'One');
    final c = BridgedChat.fromJson({
      'id': 'c',
      'platform': 'telegram',
      'kind': 'dm',
      'caps': {'buttons': true, 'reply_keyboard': true, 'bot_commands': true, 'web_app': true},
      'bot': {
        'description': 'Helps',
        'commands': [
          {'command': 'start', 'description': 'Begin'},
        ],
        'menu_text': 'Open',
        'menu_url': 'https://m.example',
      },
    });
    expect(c.caps.buttons && c.caps.replyKeyboard && c.caps.botCommands && c.caps.webApp, isTrue);
    expect(c.bot!.commands.single.command, 'start');
    expect(c.bot!.menuUrl, 'https://m.example');
    expect(BridgedCaps.fromJson({}).buttons, isFalse, reason: 'nothing a network does not say is on');
    expect(BridgedMessage.fromJson({'id': '2', 'sender': <String, dynamic>{}}).buttons, isEmpty);
  });

  test('the bot keyboard in force is the newest one, unless hidden, or one-time and answered', () async {
    final api = FakeMessengerApi()..chatList = [chatOf(caps: telegramCaps)];
    final deps = fakeDeps(messenger: api);
    final repo = deps.messengers!;
    await repo.init();
    const keys = [
      [BridgedButton(id: 'k0.0', text: 'A', kind: 'text')],
    ];
    api.messages['chat1'] = [withButtons('1', 'menu', keyboard: const BridgedKeyboard(rows: keys), ts: 1)];
    await repo.openChat('chat1');
    expect(repo.keyboardOf('chat1')!.rows.single.single.text, 'A');
    api.messages['chat1'] = [
      withButtons('1', 'menu', keyboard: const BridgedKeyboard(rows: keys), ts: 1),
      withButtons('2', 'bye', keyboard: const BridgedKeyboard(hide: true), ts: 2),
    ];
    await repo.openChat('chat1');
    expect(repo.keyboardOf('chat1'), isNull, reason: 'a later message hides it');
    api.messages['chat1'] = [
      withButtons('1', 'menu', keyboard: const BridgedKeyboard(rows: keys, oneTime: true), ts: 1),
    ];
    await repo.openChat('chat1');
    expect(repo.keyboardOf('chat1'), isNotNull);
    api.messages['chat1'] = [
      withButtons('1', 'menu', keyboard: const BridgedKeyboard(rows: keys, oneTime: true), ts: 1),
      withButtons('2', 'A', me: true, ts: 2),
    ];
    await repo.openChat('chat1');
    expect(repo.keyboardOf('chat1'), isNull, reason: 'a one-time keyboard goes once the person answered');
    repo.dispose();
  });

  test('a chat with a bot is read once for its commands, and only where the network has buttons', () async {
    final api = FakeMessengerApi()
      ..chatList = [chatOf(caps: telegramCaps), chatOf(id: 'chat2', caps: const BridgedCaps(reply: true))];
    api.chatInfo['chat1'] = const BridgedChat(
      id: 'chat1',
      platform: 'telegram',
      title: 'HelperBot',
      kind: 'dm',
      bot: BotInfo(
        commands: [BotCommand(command: 'start', description: 'Begin')],
      ),
    );
    final deps = fakeDeps(messenger: api);
    final repo = deps.messengers!;
    await repo.init();
    await repo.openChat('chat1');
    await repo.openChat('chat2');
    await Future<void>.delayed(Duration.zero);
    expect(repo.botOf('chat1')!.commands.single.command, 'start');
    expect(repo.botOf('chat2'), isNull);
    repo.dispose();
  });

  group('in the chat screen', () {
    late FakeMessengerApi api;

    Future<MessengerRepository> open(
      WidgetTester tester, {
      BridgedCaps caps = telegramCaps,
      List<BridgedMessage>? messages,
    }) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      api = FakeMessengerApi()
        ..chatList = [chatOf(caps: caps)]
        ..messages['chat1'] =
            messages ??
            [
              withButtons(
                '1',
                'Choose one',
                ts: 1,
                buttons: const [
                  [
                    BridgedButton(id: 'i0.0', text: 'Yes please', kind: 'callback'),
                    BridgedButton(id: 'i0.1', text: 'Read docs', kind: 'url', url: 'https://example.org'),
                  ],
                  [BridgedButton(id: 'i1.0', text: 'Pay now', kind: 'buy')],
                ],
              ),
            ];
      api.chatInfo['chat1'] = BridgedChat(
        id: 'chat1',
        platform: 'telegram',
        title: 'HelperBot',
        kind: 'dm',
        caps: caps,
        bot: const BotInfo(
          commands: [
            BotCommand(command: 'start', description: 'Begin here'),
            BotCommand(command: 'help', description: 'Get help'),
          ],
        ),
      );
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
      await tester.pump();
      return repo;
    }

    testWidgets('buttons under a message draw, and a callback press reaches the network', (tester) async {
      final repo = await open(tester);
      expect(find.text('Yes please'), findsOneWidget);
      expect(find.text('Read docs'), findsOneWidget);
      expect(find.text('Pay now'), findsOneWidget);
      api.pressResult = const ButtonResult(text: 'Done!');
      await tester.tap(find.text('Yes please'));
      await tester.pump();
      await tester.pump();
      expect(api.pressed, ['chat1|1|i0.0']);
      expect(find.text('Done!'), findsOneWidget, reason: "the bot's answer shows");
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).clearSnackBars();
      await tester.pump();
      await tester.tap(find.text('Pay now'));
      await tester.pump();
      await tester.pump();
      expect(api.pressed.length, 1, reason: 'a button the app cannot do reaches no one');
      expect(find.text('This button needs something the app cannot do yet.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('a network without buttons draws none', (tester) async {
      final repo = await open(tester, caps: const BridgedCaps(reply: true));
      expect(find.text('Yes please'), findsNothing);
      expect(find.text('Choose one'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets(
      "a bot's keyboard shows below the text field, swaps with the phone's keyboard and never covers the last message",
      (tester) async {
        final repo = await open(
          tester,
          messages: [
            withButtons(
              '1',
              'Main menu',
              ts: 1,
              keyboard: const BridgedKeyboard(
                rows: [
                  [
                    BridgedButton(id: 'k0.0', text: 'Orders', kind: 'text'),
                    BridgedButton(id: 'k0.1', text: 'Support', kind: 'text'),
                  ],
                  [BridgedButton(id: 'k1.0', text: 'Settings', kind: 'text')],
                  [
                    BridgedButton(id: 'k2.0', text: 'About', kind: 'text'),
                    BridgedButton(id: 'k2.1', text: 'Help', kind: 'text'),
                  ],
                  [BridgedButton(id: 'k3.0', text: 'Back', kind: 'text')],
                ],
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const ValueKey('bot-keyboard')), findsOneWidget);
        final field = tester.getRect(find.byType(TextField).last);
        final keys = tester.getRect(find.byKey(const ValueKey('bot-keyboard')));
        expect(
          keys.top,
          greaterThanOrEqualTo(field.bottom),
          reason: 'the keyboard is below the text field, as in Telegram',
        );
        final last = tester.getRect(find.textContaining('Main menu'));
        expect(last.bottom, lessThanOrEqualTo(keys.top), reason: 'the list shrinks so the last message stays visible');
        // Tapping the text field brings the phone keyboard: the bot keyboard steps aside.
        await tester.tap(find.byType(TextField).last);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const ValueKey('bot-keyboard')), findsNothing);
        // The toggle button brings it back (and the phone keyboard goes).
        await tester.tap(find.byKey(const ValueKey('bot-keyboard-toggle')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const ValueKey('bot-keyboard')), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField).last).focusNode!.hasFocus, isFalse);
        await tester.tap(find.text('Support'));
        await tester.pump();
        await tester.pump();
        expect(api.sent.map((s) => s.text), ['Support']);
        await tester.tap(find.byKey(const ValueKey('bot-keyboard-toggle')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const ValueKey('bot-keyboard')), findsNothing);
        await tester.pumpWidget(const SizedBox());
        repo.dispose();
      },
    );

    testWidgets('typing a slash lists the bot commands and a tap sends one', (tester) async {
      final repo = await open(tester, messages: [withButtons('1', 'Hello', ts: 1)]);
      await tester.enterText(find.byType(TextField).last, '/');
      await tester.pump();
      expect(find.text('Begin here'), findsOneWidget);
      expect(find.text('Get help'), findsOneWidget);
      expect(
        find.text('/btw'),
        findsNothing,
        reason: "the prompt commands would only reach the bot, so they are not offered in a bot's chat",
      );
      await tester.tap(find.text('Get help'));
      await tester.pump();
      await tester.pump();
      expect(api.sent.map((s) => s.text), ['/help']);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });
  });
}
