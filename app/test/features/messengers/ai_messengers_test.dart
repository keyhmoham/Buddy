import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:buddy/src/features/messengers/presentation/ai_messengers.dart';
import 'package:buddy/src/features/messengers/presentation/connected_messengers_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

MessengerPlatform _platform(
  String id,
  String name, {
  bool connected = false,
  bool startChat = true,
}) => MessengerPlatform(
  id: id,
  name: name,
  state: 'up',
  support: 'supported',
  flows: const [LoginFlow(id: 'f', name: 'Sign in')],
  logins: connected
      ? [MessengerLogin(id: 'l1', name: 'me', state: 'CONNECTED', platform: id)]
      : const [],
  startChat: StartChatInfo(
    supported: startChat,
    kind: 'name',
    hint: 'Name',
    example: '',
  ),
);

void main() {
  group('which chat is whose', () {
    AiMessenger ai(String id) => aiMessengers.firstWhere((a) => a.id == id);

    test(
      'Grok Bot and Dots are direct Slack chats named for them, not other Slack chats or other networks',
      () {
        expect(
          ai('grokbot').owns(chatOf(platform: 'slack', title: 'Grok')),
          isTrue,
        );
        expect(
          ai('dots').owns(chatOf(platform: 'slack', title: 'ChatGPT Dots')),
          isTrue,
        );
        expect(
          ai('dots').owns(chatOf(platform: 'slack', title: 'Grok')),
          isFalse,
        );
        expect(
          ai('grokbot').owns(chatOf(platform: 'telegram', title: 'Grok')),
          isFalse,
        );
        expect(
          ai('grokbot').owns(chatOf(platform: 'slack', title: 'general')),
          isFalse,
        );
        expect(
          ai('grokbot').owns(
            const BridgedChat(
              id: 'c',
              platform: 'slack',
              title: 'grok-team',
              kind: 'channel',
            ),
          ),
          isFalse,
          reason: 'a channel is not the bot',
        );
      },
    );

    test(
      'Muse is the WhatsApp chat named Muse; Duet is every claude.ai chat',
      () {
        expect(
          ai('muse').owns(chatOf(platform: 'whatsapp', title: 'Muse')),
          isTrue,
        );
        expect(
          ai('muse').owns(chatOf(platform: 'whatsapp', title: 'Mum')),
          isFalse,
        );
        expect(
          ai('duet').owns(chatOf(platform: 'claudeai', title: 'Trip plan')),
          isTrue,
        );
        expect(
          ai('duet').owns(chatOf(platform: 'slack', title: 'Trip plan')),
          isFalse,
        );
      },
    );

    test('every assistant says its limits in both languages', () {
      for (final a in aiMessengers) {
        for (final w in [a.en, a.fa]) {
          expect(w.steps, isNotEmpty);
          expect(w.limits, isNotEmpty);
        }
      }
    });
  });

  group('in the Messengers screen', () {
    Future<(MessengerRepository, FakeMessengerApi, List<BridgedChat>)> open(
      WidgetTester tester,
      FakeMessengerApi api,
    ) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = MessengerRepository(api);
      final opened = <BridgedChat>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MessengersPanel(
                repo: repo,
                api: api,
                onOpenChat: opened.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        repo.dispose();
      });
      return (repo, api, opened);
    }

    testWidgets(
      'the four are listed with their route, and Muse says WhatsApp',
      (tester) async {
        final api = FakeMessengerApi()
          ..platformList = [
            _platform('slack', 'Slack'),
            _platform('whatsapp', 'WhatsApp'),
          ];
        await open(tester, api);
        for (final n in ['Grok Bot', 'ChatGPT Dots', 'Claude Duet', 'Muse']) {
          expect(find.text(n), findsOneWidget, reason: n);
        }
        // Nothing is said of one that can be connected; the row opens it.
        expect(find.text('Connected'), findsNothing);
        // Claude's route is not on this server: it says so instead of hiding.
        expect(
          find.textContaining('Not available on this server', findRichText: true),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'not connected: the sheet explains the route and risks and offers to connect Slack',
      (tester) async {
        final api = FakeMessengerApi()
          ..platformList = [_platform('slack', 'Slack')];
        await open(tester, api);
        await tester.tap(find.byKey(const ValueKey('ai-grokbot')));
        await tester.pumpAndSettle();
        expect(
          find.text('Through Slack. xAI\'s Grok, as a chat, through Slack.'),
          findsOneWidget,
        );
        expect(find.text('How it connects'), findsOneWidget);
        expect(find.text('Limits and risks'), findsOneWidget);
        expect(find.text('Connect Slack'), findsOneWidget);
      },
    );

    testWidgets('connected with its chat: the button opens that chat', (
      tester,
    ) async {
      final api = FakeMessengerApi()
        ..platformList = [_platform('slack', 'Slack', connected: true)]
        ..chatList = [
          chatOf(id: 'g1', platform: 'slack', title: 'Grok'),
          chatOf(id: 'x', platform: 'slack', title: 'Dana'),
        ];
      final (repo, _, opened) = await open(tester, api);
      await repo.init();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai-grokbot')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Grok Bot'));
      await tester.pumpAndSettle();
      expect(opened.map((c) => c.id), ['g1']);
    });

    testWidgets('connected without its chat: it can start one by name', (
      tester,
    ) async {
      final api = FakeMessengerApi()
        ..platformList = [_platform('whatsapp', 'WhatsApp', connected: true)];
      await open(tester, api);
      await tester.tap(find.byKey(const ValueKey('ai-muse')));
      await tester.pumpAndSettle();
      expect(find.text('Start a chat with Muse'), findsOneWidget);
    });
  });
}
