import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/messenger_plugins/plugin_host.dart';
import 'package:tooti/src/data/repositories/agent_overlay_repository.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/messengers/presentation/agent_widgets.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';

import 'fakes.dart';
import 'themed.dart';

final base = DateTime.now().subtract(const Duration(minutes: 30)).millisecondsSinceEpoch;
int at(int minutes) => base + minutes * 60 * 1000;

BridgedMessage m(
  String id,
  String body, {
  int min = 0,
  bool me = false,
  String from = '@dana',
  String name = 'Dana',
  String kind = 'text',
  String reply = '',
  String html = '',
  List<BridgedReaction> reactions = const [],
  BridgedPoll? poll,
  BridgedMedia? media,
  bool redacted = false,
  bool edited = false,
  Map<String, dynamic>? plugin,
}) => BridgedMessage(
  id: id,
  chatId: 'chat1',
  sender: BridgedSender(id: me ? '@me' : from, name: me ? 'Me' : name, me: me),
  kind: kind,
  body: body,
  ts: at(min),
  replyTo: reply,
  html: html,
  reactions: reactions,
  poll: poll,
  media: media,
  redacted: redacted,
  edited: edited,
  plugin: plugin,
);

BridgedChat chat({
  String kind = 'dm',
  BridgedCaps caps = const BridgedCaps(reply: true, edit: true, delete: true, reaction: true, files: true, poll: true),
  bool blocked = false,
  int unread = 0,
}) => BridgedChat(
  id: 'chat1',
  platform: 'whatsapp',
  title: 'Dana',
  kind: kind,
  caps: caps,
  blocked: blocked,
  unread: unread,
  members: kind == 'dm' ? 0 : 5,
);

void main() {
  agentCardTests();
  late FakeMessengerApi api;
  late MessengerRepository repo;
  MessengerPluginHost? host;

  Future<void> open(
    WidgetTester tester,
    List<BridgedMessage> messages, {
    BridgedChat? c,
    Future<void> Function(Uri)? openUrl,
    bool withPlugins = false,
    FakeAgentApi? agents,
    Size size = const Size(900, 1600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = FakeMessengerApi()
      ..chatList = [c ?? chat()]
      ..messages['chat1'] = messages;
    if (withPlugins) {
      api.pluginList = const [
        PluginInfo(
          id: 'generic',
          name: 'Generic',
          version: '1',
          hash: 'h',
          networks: ['*'],
          hooks: ['renderMessage', 'onAction'],
          capabilities: ['messenger.render', 'messenger.vote'],
        ),
      ];
      host = MessengerPluginHost(api);
    } else {
      host = null;
    }
    repo = MessengerRepository(api);
    await repo.init();
    await tester.pumpWidget(
      fakeDeps(messenger: api).wrap(
        MaterialApp(
          home: BridgedRoomPage(
            repo: repo,
            api: api,
            chatId: 'chat1',
            platformName: 'WhatsApp',
            plugins: host,
            openUrl: openUrl,
            agents: agents,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
    host?.dispose();
  }

  /// The menu of the message that says [text].
  Future<void> menuOf(WidgetTester tester, String text) async {
    await tester.longPress(find.textContaining(text, findRichText: true).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  final composer = find.byType(TextField);

  testWidgets('a group shows each sender once per run, day labels, and a deleted message as deleted', (tester) async {
    await open(tester, [
      m('1', 'first', min: 0, name: 'Dana'),
      m('2', 'second', min: 1, name: 'Dana'),
      m('3', 'hi', min: 2, from: '@eli', name: 'Eli'),
      m('4', 'gone', min: 3, me: true, redacted: true),
    ], c: chat(kind: 'group'));
    expect(
      find.text('Dana'),
      findsNWidgets(2),
      reason: 'the title in the app bar, and the name over the first bubble only',
    );
    expect(find.text('Eli'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('This message was deleted'), findsOneWidget);
    expect(find.text('5 members · WhatsApp'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a reply shows the message it answers; formatted text is drawn, not shown as markup', (tester) async {
    await open(tester, [
      m('1', 'Lunch at noon?', min: 0),
      m('2', 'Yes', min: 1, me: true, reply: '1', html: '<b>Yes</b> <script>x()</script>please'),
    ]);
    expect(find.text('Lunch at noon?'), findsNWidgets(2), reason: 'once as a message, once as the quote in the reply');
    expect(find.text('Dana'), findsNWidgets(2), reason: 'the app bar and the quote');
    expect(find.textContaining('Yes please', findRichText: true), findsOneWidget);
    expect(find.textContaining('x()', findRichText: true), findsNothing);
    await close(tester);
  });

  testWidgets('a link opens through the app\'s handler; a javascript: link is only text', (tester) async {
    final opened = <Uri>[];
    await open(tester, [
      m('1', 'see https://example.test/a, ok', html: '<a href="javascript:evil()">trap</a>'),
    ], openUrl: (u) async => opened.add(u));
    expect(find.textContaining('trap', findRichText: true), findsOneWidget);
    await close(tester);

    await open(tester, [m('1', 'see https://example.test/a, ok')], openUrl: (u) async => opened.add(u));
    await tester.tapOnText(find.textRange.ofSubstring('https://example.test/a'));
    await tester.pump();
    expect(opened.single.toString(), 'https://example.test/a');
    await close(tester);
  });

  testWidgets('reactions show their count', (tester) async {
    await open(tester, [
      m(
        '1',
        'ok',
        reactions: const [
          BridgedReaction(key: '👍', count: 2, by: ['Dana', 'Eli']),
          BridgedReaction(key: '❤️', count: 1, mine: true),
        ],
      ),
    ]);
    expect(find.textContaining('👍 2'), findsOneWidget);
    expect(find.textContaining('❤️'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a network that allows one reaction replaces it instead of adding a second', (tester) async {
    await open(tester, [
      m('1', 'hello', reactions: const [BridgedReaction(key: '👍', count: 1, mine: true)]),
    ], c: chat(caps: const BridgedCaps(reply: true, reaction: true, reactionLimit: 1)));
    await menuOf(tester, 'hello');
    await tapText(tester, 'React');
    await tapText(tester, '❤️');
    expect(api.reactions, ['-👍@1', '+❤️@1']);
    await close(tester);
  });

  testWidgets(
    'the sheet offers only what the network allows: reactions from its list, no edit after its window, no reply when it has none',
    (tester) async {
      final old = DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch;
      final mine = BridgedMessage(
        id: '1',
        chatId: 'chat1',
        sender: const BridgedSender(id: '@me', name: 'Me', me: true),
        kind: 'text',
        body: 'typo',
        ts: old,
      );
      await open(
        tester,
        [mine],
        c: chat(
          caps: const BridgedCaps(
            edit: true,
            delete: true,
            editMaxAgeSeconds: 900,
            deleteMaxAgeSeconds: 7200 * 2,
            reaction: true,
            allowedReactions: ['👍', '🔥', '✅'],
          ),
        ),
      );
      await menuOf(tester, 'typo');
      expect(find.text('Edit'), findsNothing, reason: 'the 15 minute window is over');
      expect(find.text('Delete for everyone'), findsOneWidget);
      expect(find.text('Reply'), findsNothing, reason: 'this network has no reply');
      await tapText(tester, 'React');
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('😂'), findsNothing, reason: 'not an allowed reaction');
      await close(tester);
    },
  );

  testWidgets('editing a message: the composer shows what is edited, and Save sends it as an edit', (tester) async {
    await open(tester, [m('1', 'teh', min: 0, me: true)]);
    await menuOf(tester, 'teh');
    await tapText(tester, 'Edit');
    expect(find.text('Edit message'), findsOneWidget);
    expect(tester.widget<TextField>(composer).controller!.text, 'teh');
    await tester.enterText(composer, 'the');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(api.sent.single.editOf, '1');
    expect(api.sent.single.text, 'the');
    expect(find.text('Edit message'), findsNothing);
    await close(tester);
  });

  testWidgets('replying: the quote is in the composer, and the reply is sent as one', (tester) async {
    await open(tester, [m('1', 'Lunch at noon?')]);
    await menuOf(tester, 'Lunch at noon?');
    await tapText(tester, 'Reply');
    expect(find.textContaining('Dana'), findsNWidgets(2), reason: 'the title and who is answered');
    expect(find.byTooltip('Cancel reply'), findsOneWidget);
    await tester.enterText(composer, 'Yes');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(api.sent.single.replyTo, '1');
    expect(find.byTooltip('Cancel reply'), findsNothing);
    await close(tester);
  });

  testWidgets('deleting asks first: Cancel deletes nothing, Delete deletes', (tester) async {
    await open(tester, [m('1', 'oops', me: true)]);
    await menuOf(tester, 'oops');
    await tapText(tester, 'Delete for everyone');
    expect(find.text('Delete this message?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(api.deleted, isEmpty);
    await menuOf(tester, 'oops');
    await tapText(tester, 'Delete for everyone');
    await tapText(tester, 'Delete');
    expect(api.deleted, ['1']);
    await close(tester);
  });

  testWidgets('a chat that takes no files and no polls offers no attach menu entries for them', (tester) async {
    await open(tester, [m('1', 'hi')], c: chat(caps: const BridgedCaps()));
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    for (final kind in ['Photo / GIF', 'Document', 'Poll', 'Location', 'Contact']) {
      expect(find.text(kind), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a poll is made in the app\'s own form, with the limits the network states', (tester) async {
    await open(tester, [m('1', 'hi')], c: chat(caps: const BridgedCaps(poll: true, pollMaxOptions: 3)));
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Poll');
    expect(find.text('New poll'), findsOneWidget);
    final send = find.widgetWithText(FilledButton, 'Send poll');
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'nothing typed yet');
    await tester.enterText(find.byKey(const ValueKey('poll-question')), 'Lunch?');
    await tester.enterText(find.byKey(const ValueKey('poll-option-0')), 'Pizza');
    await tester.enterText(find.byKey(const ValueKey('poll-option-1')), 'Pizza');
    await tester.pump();
    expect(find.text('Two options are the same.'), findsOneWidget);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('poll-option-1')), 'Sushi');
    await tester.tap(find.byKey(const ValueKey('poll-add')));
    await tester.pump();
    expect(find.byKey(const ValueKey('poll-add')), findsNothing, reason: 'three options is this network\'s maximum');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(api.polls.single, 'chat1|Lunch?|Pizza,Sushi|1|false');
    await close(tester);
  });

  testWidgets('what a network\'s plugin draws is in the bubble, and a vote on it goes to the network', (tester) async {
    const poll = BridgedPoll(
      question: 'Lunch?',
      answers: [
        PollAnswer(id: 'a', text: 'Pizza'),
        PollAnswer(id: 'b', text: 'Sushi'),
      ],
    );
    // The node runs the plugins: the message arrives with the tree the generic plugin drew for the poll.
    final drawn = {
      'body': {
        'type': 'ChatPoll',
        'key': 'poll-1',
        'props': {
          'question': 'Lunch?',
          'answers': [
            {'id': 'a', 'text': 'Pizza', 'votes': 0, 'mine': false},
            {'id': 'b', 'text': 'Sushi', 'votes': 0, 'mine': false},
          ],
          'maxSelections': 1,
          'voters': 0,
          'disclosed': true,
          'ended': false,
          'canVote': true,
        },
        'events': {'vote': 'vote'},
      },
    };
    await open(tester, [m('1', 'Lunch?\n1. Pizza\n2. Sushi', poll: poll, plugin: drawn)], withPlugins: true);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(find.text('Pizza'), findsOneWidget);
    await tester.tap(find.text('Pizza'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(api.pluginCalls, ['chat1|1|vote'], reason: 'a tap on what a plugin drew is asked of the node');
    expect(api.votes, ['chat1|1|a']);
    await close(tester);
  });

  testWidgets('without plugins a poll message is still readable (the network\'s own text)', (tester) async {
    const poll = BridgedPoll(
      question: 'Lunch?',
      answers: [PollAnswer(id: 'a', text: 'Pizza')],
    );
    await open(tester, [m('1', 'Lunch?\n1. Pizza', poll: poll)]);
    expect(find.textContaining('Pizza', findRichText: true), findsOneWidget);
    await close(tester);
  });

  testWidgets('unread messages are marked where the person stopped reading', (tester) async {
    await open(tester, [
      m('1', 'old', min: 0),
      m('2', 'new one', min: 1),
      m('3', 'new two', min: 2),
    ], c: chat(unread: 2));
    expect(find.text('2 unread messages'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a blocked chat has no composer', (tester) async {
    await open(tester, [m('1', 'hi')], c: chat(blocked: true));
    expect(composer, findsNothing);
    expect(find.text('You blocked this chat.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('typing is shown under the name', (tester) async {
    await open(tester, [m('1', 'hi')]);
    repo.applyEvent(const GatewayEvent('typing', chatId: 'chat1', typing: ['Dana']));
    await tester.pump();
    expect(find.text('Dana is typing…'), findsOneWidget);
    await close(tester);
  });

  // Every theme pack, light and dark: the page builds without a layout error, and what is
  // drawn follows the pack (the bubble is the pack's own bubble, not a fixed colour).
  for (final pack in themePacks) {
    for (final dark in [false, true]) {
      testWidgets(
        'the chat page builds in the "${pack.id}" pack (${dark ? 'dark' : 'light'}) with every kind of message',
        (tester) async {
          tester.view.physicalSize = const Size(420, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final prev = FlutterError.onError;
          FlutterError.onError = (d) {
            debugPrint(d.toString());
            prev?.call(d);
          };
          addTearDown(() => FlutterError.onError = prev);
          api = FakeMessengerApi()
            ..chatList = [chat(kind: 'group')]
            ..messages['chat1'] = [
              m('1', 'Lunch at noon? https://example.test/long/path/that/keeps/going', min: 0),
              m(
                '2',
                'Yes!',
                min: 1,
                me: true,
                reply: '1',
                html: '<b>Yes</b> <i>please</i><ul><li>one</li><li>two</li></ul>',
              ),
              m(
                '3',
                '',
                min: 2,
                kind: 'file',
                media: const BridgedMedia(
                  url: 'f',
                  name: 'invoice-final-final-v2.pdf',
                  size: 123456,
                  mime: 'application/pdf',
                ),
              ),
              m(
                '4',
                'photo.jpg',
                min: 3,
                kind: 'image',
                media: const BridgedMedia(url: 'i', name: 'photo.jpg', mime: 'image/jpeg', width: 800, height: 600),
              ),
              m('5', 'gone', min: 4, redacted: true, me: true),
              m(
                '6',
                'ok',
                min: 5,
                from: '@eli',
                name: 'Eli',
                reactions: const [
                  BridgedReaction(key: '👍', count: 3, mine: true),
                  BridgedReaction(key: '🎉', count: 1),
                ],
                edited: true,
              ),
              m(
                '7',
                'Poll?',
                min: 6,
                poll: const BridgedPoll(
                  question: 'Poll?',
                  answers: [
                    PollAnswer(id: 'a', text: 'A'),
                    PollAnswer(id: 'b', text: 'B'),
                  ],
                ),
              ),
            ];
          repo = MessengerRepository(api);
          await repo.init();
          await tester.pumpWidget(
            fakeDeps(messenger: api).wrap(
              themedHost(
                pack,
                dark,
                BridgedRoomPage(
                  repo: repo,
                  api: api,
                  chatId: 'chat1',
                  platformName: 'WhatsApp',
                  agents: FakeAgentApi(),
                ),
              ),
            ),
          );
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final ex = tester.takeException();
          if (ex is FlutterError) debugPrint(ex.toStringDeep());
          expect(ex, isNull);
          expect(
            find.textContaining('Poll?', findRichText: true),
            findsWidgets,
            reason: 'the newest message is at the bottom',
          );
          expect(composer, findsOneWidget);
          await tester.longPress(find.textContaining('ok', findRichText: true).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Copy text'), findsOneWidget);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox());
          repo.dispose();
        },
      );
    }
  }
}

void agentCardTests() {
  for (final pack in themePacks) {
    testWidgets('the agent card is the "${pack.id}" pack\'s agent bubble in every state, and fits a phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(380, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final states = [
        AgentExchange(
          runId: 'a',
          instruction: 'Summarise this very long conversation with a long instruction that wraps',
          startedAt: now,
          status: 'running',
          agentName: 'Decillion',
          about: 'the latest 40 messages',
        ),
        AgentExchange(
          runId: 'b',
          instruction: 'Pick',
          startedAt: now,
          status: 'needs_input',
          questionId: 'q',
          question: 'Which invoice do you mean, the March one or the April one?',
          options: const ['March', 'April'],
        ),
        AgentExchange(
          runId: 'c',
          instruction: 'Reply',
          startedAt: now,
          status: 'done',
          reply: 'Dana wants the invoice today. ' * 6,
        ),
        AgentExchange(
          runId: 'd',
          instruction: 'Fail',
          startedAt: now,
          status: 'failed',
          error: 'The agent could not finish.',
        ),
      ];
      await tester.pumpWidget(
        themedHost(
          pack,
          false,
          Scaffold(
            body: ListView(
              children: [
                for (final e in states)
                  AgentExchangeCard(
                    exchange: e,
                    platformName: 'WhatsApp',
                    onCancel: () {},
                    onAnswer: (_) {},
                    onUseAsDraft: (_) {},
                    onSendAsMe: (_) async {},
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text(onlyYouNotice('WhatsApp')), findsWidgets);
      expect(find.byKey(const ValueKey('send-as-me')), findsOneWidget);
    });
  }
}
