import 'dart:async';

import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/data/repositories/agent_overlay_repository.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:buddy/src/domain/models/gateway_exception.dart';

void main() {
  group('MessengerRepository', () {
    late FakeMessengerApi api;
    late MessengerRepository repo;

    setUp(() {
      api = FakeMessengerApi();
      repo = MessengerRepository(api, pollEvery: const Duration(milliseconds: 30), messagePollEvery: const Duration(milliseconds: 30));
    });
    tearDown(() => repo.dispose());

    test('a server without a gateway shows nothing and is not asked for chats', () async {
      api.isAvailable = false;
      api.chatList = [chatOf()];
      await repo.init();
      expect(repo.available, isFalse);
      expect(repo.chats, isEmpty);
    });

    test('a chat of a network the account list has not caught up with reads the accounts again', () async {
      MessengerPlatform slack(bool on) => MessengerPlatform(
            id: 'slack',
            name: 'Slack',
            state: 'up',
            support: 'supported',
            logins: [if (on) const MessengerLogin(id: 'l1', name: 'work', state: 'CONNECTED')],
          );
      api.platformList = [slack(false)];
      api.chatList = [chatOf(platform: 'slack')];
      await repo.init();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.connectedIds, isNot(contains('slack')));

      // The account shows up on the node; a 'bridge' event makes the repository ask again.
      api.platformList = [slack(true)];
      repo.applyEvent(const GatewayEvent('bridge', platform: 'slack', state: 'CONNECTED'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.connectedIds, contains('slack'));
    });

    test('a short or empty read during a sync does not make a connected network\'s chats vanish', () async {
      api.platformList = [
        const MessengerPlatform(id: 'slack', name: 'Slack', state: 'up', support: 'supported', logins: [MessengerLogin(id: 'l1', name: 'work', state: 'CONNECTED')]),
      ];
      api.chatList = [chatOf(id: 'a', platform: 'slack'), chatOf(id: 'b', platform: 'slack')];
      await repo.init();
      expect(repo.chats.map((c) => c.id).toSet(), {'a', 'b'});

      // The node answers with nothing while it reconnects, then with one chat while it reads the rest.
      api.chatList = [];
      await repo.refreshChats();
      expect(repo.chats.map((c) => c.id).toSet(), {'a', 'b'});
      repo.applyEvent(const GatewayEvent('snapshot', snapshot: []));
      expect(repo.chats.map((c) => c.id).toSet(), {'a', 'b'});

      // A chat that was removed stays removed.
      repo.applyEvent(const GatewayEvent('chat_remove', chatId: 'b'));
      await repo.refreshChats();
      expect(repo.chats.map((c) => c.id), ['a']);
    });

    test('chats come newest first', () async {
      api.chatList = [chatOf(id: 'a', activity: 1), chatOf(id: 'b', activity: 9), chatOf(id: 'c', activity: 5)];
      await repo.init();
      expect(repo.chats.map((c) => c.id), ['b', 'c', 'a']);
    });

    test('opening a chat loads its messages and marks it read', () async {
      api.chatList = [chatOf()];
      api.messages['chat1'] = [msg(r'$1', 'hi', ts: 1), msg(r'$2', 'there', ts: 2)];
      await repo.init();
      await repo.openChat('chat1');
      expect(repo.messagesOf('chat1').map((m) => m.body), ['hi', 'there']);
    });

    test('messages of one second keep the order they were written in, whatever their (random) ids are', () async {
      api.chatList = [chatOf()];
      // WhatsApp times to the second and its ids are random: by id these would read "a", "m", "z".
      api.messages['chat1'] = [msg('3EB0Z', 'one', ts: 5000), msg('3EB0A', 'two', ts: 5001), msg('3EB0M', 'three', ts: 5002), msg('3EB0B', 'same second, later', ts: 5002)];
      await repo.init();
      await repo.openChat('chat1');
      expect(repo.messagesOf('chat1').map((m) => m.body), ['one', 'two', 'three', 'same second, later']);
      // A live one of the same instant lands after what is there, and numeric ids (Telegram's) go by number.
      repo.applyEvent(GatewayEvent('message', chatId: 'chat1', message: msg('3EB0A1', 'live', ts: 5002)));
      expect(repo.messagesOf('chat1').last.body, 'live');
      expect(orderMessages([msg('100', 'b', ts: 9), msg('99', 'a', ts: 9)]).map((m) => m.body), ['a', 'b']);
    });

    test('clearing a chat the network emptied keeps it, empty, at the end of the list', () async {
      api.chatList = [chatOf(id: 'a', activity: 9), chatOf(id: 'b', activity: 5)];
      api.messages['a'] = [msg(r'$1', 'hi', chat: 'a')];
      await repo.init();
      await repo.openChat('a');
      api.clearAnswer = ChatClearResult(chat: chatOf(id: 'a', activity: 0), scope: 'network');
      final r = await repo.clearChat('a');
      expect(r.onNetwork, isTrue);
      expect(repo.messagesOf('a'), isEmpty);
      expect(repo.chats.map((c) => c.id), ['b', 'a']);
    });

    test('clearing a chat the network deleted takes it out of the list, and it comes back when someone writes', () async {
      api.chatList = [chatOf(id: 'a'), chatOf(id: 'b', activity: 5)];
      await repo.init();
      api.clearAnswer = ChatClearResult(chat: chatOf(id: 'a'), scope: 'network', removed: true);
      await repo.clearChat('a');
      expect(repo.chats.map((c) => c.id), ['b']);
      await repo.refreshChats();
      api.chatList = [chatOf(id: 'b', activity: 5)];
      await repo.refreshChats();
      expect(repo.chats.map((c) => c.id), ['b']);
      repo.applyEvent(GatewayEvent('chat', chatId: 'a', chat: chatOf(id: 'a', activity: 50)));
      expect(repo.chats.map((c) => c.id), ['a', 'b']);
    });

    test('stream events update chats, messages and typing; a message for an unopened chat is ignored', () async {
      api.chatList = [chatOf(id: 'a', activity: 1)];
      api.messages['a'] = [msg(r'$1', 'hi', chat: 'a')];
      await repo.init();
      await repo.openChat('a');

      repo.applyEvent(GatewayEvent('message', chatId: 'a', message: msg(r'$2', 'new', ts: 5, chat: 'a')));
      expect(repo.messagesOf('a').map((m) => m.body), ['hi', 'new']);

      repo.applyEvent(GatewayEvent('message', chatId: 'zzz', message: msg(r'$9', 'stray', chat: 'zzz')));
      expect(repo.messagesOf('zzz'), isEmpty);

      repo.applyEvent(const GatewayEvent('typing', chatId: 'a', typing: ['Dana']));
      expect(repo.typingIn('a'), ['Dana']);
      repo.applyEvent(const GatewayEvent('typing', chatId: 'a'));
      expect(repo.typingIn('a'), isEmpty);

      repo.applyEvent(GatewayEvent('chat', chat: chatOf(id: 'b', activity: 9)));
      expect(repo.chats.first.id, 'b');
      repo.applyEvent(const GatewayEvent('chat_remove', chatId: 'a'));
      expect(repo.chat('a'), isNull);
      expect(repo.messagesOf('a'), isEmpty);
    });

    test('an edit replaces the message instead of adding a second one', () async {
      api.chatList = [chatOf()];
      api.messages['chat1'] = [msg(r'$1', 'first')];
      await repo.init();
      await repo.openChat('chat1');
      repo.applyEvent(GatewayEvent('message_update', chatId: 'chat1', message: msg(r'$1', 'first (edited)')));
      expect(repo.messagesOf('chat1').map((m) => m.body), ['first (edited)']);
    });

    test('with no event stream (web) it polls chats and the open chat', () async {
      api.streaming = false;
      api.chatList = [chatOf(id: 'a')];
      api.messages['a'] = [msg(r'$1', 'hi', chat: 'a')];
      await repo.init();
      await repo.openChat('a');
      repo.startLive();
      repo.watch('a');

      api.chatList = [chatOf(id: 'a'), chatOf(id: 'b', activity: 9)];
      api.messages['a'] = [msg(r'$1', 'hi', chat: 'a'), msg(r'$2', 'later', ts: 2, chat: 'a')];
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(repo.chats.map((c) => c.id), contains('b'));
      expect(repo.messagesOf('a').map((m) => m.body), ['hi', 'later']);
      repo.stopLive();
    });

    test('sending goes to the gateway once, as typed, and nothing else is sent', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.send('chat1', 'on my way', replyTo: r'$1');
      expect(api.sent, hasLength(1));
      expect(api.sent.single.text, 'on my way');
      expect(api.sent.single.replyTo, r'$1');
    });

    test('a sent message is on screen at once, before the network answers, and is replaced (not doubled) by the real one', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.openChat('chat1');
      final gate = Completer<void>();
      api.sendGate = gate.future;
      final sending = repo.send('chat1', 'hello there');
      await Future<void>.delayed(Duration.zero);
      expect(repo.messagesOf('chat1').map((m) => m.body), ['hello there']);
      expect(repo.messagesOf('chat1').single.sender.me, isTrue);
      expect(repo.isUnconfirmed(repo.messagesOf('chat1').single.id), isTrue);
      gate.complete();
      await sending;
      await Future<void>.delayed(Duration.zero);
      final shown = repo.messagesOf('chat1');
      expect(shown.map((m) => m.body), ['hello there']);
      expect(repo.isUnconfirmed(shown.single.id), isFalse);
    });

    test('a send answered by the live feed before the call returns is not shown twice', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.openChat('chat1');
      final gate = Completer<void>();
      api.sendGate = gate.future;
      final sending = repo.send('chat1', 'once');
      await Future<void>.delayed(Duration.zero);
      repo.applyEvent(GatewayEvent('message', message: msg(r'$sent1', 'once', ts: 1001, me: true, chat: 'chat1')));
      gate.complete();
      await sending;
      await Future<void>.delayed(Duration.zero);
      expect(repo.messagesOf('chat1').map((m) => m.body), ['once']);
    });

    test('a refused send takes its echo back and an edit has none', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.openChat('chat1');
      api.failSend = true;
      await expectLater(repo.send('chat1', 'nope'), throwsA(isA<GatewayException>()));
      expect(repo.messagesOf('chat1'), isEmpty);
      api.failSend = false;
      final gate = Completer<void>();
      api.sendGate = gate.future;
      final editing = repo.send('chat1', 'fixed', editOf: r'$1');
      await Future<void>.delayed(Duration.zero);
      expect(repo.messagesOf('chat1'), isEmpty);
      gate.complete();
      await editing;
    });

    test('a refused send reaches the caller as a message the person can read', () async {
      api.chatList = [chatOf()];
      api.failSend = true;
      await repo.init();
      await expectLater(repo.send('chat1', 'x'), throwsA(isA<GatewayException>().having((e) => e.message, 'message', contains('longer'))));
    });

    test('agent access is stored on the chat, both ways', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.setAgentAccess('chat1', true);
      expect(repo.chat('chat1')!.agentAccess, isTrue);
      await repo.setAgentAccess('chat1', false);
      expect(repo.chat('chat1')!.agentAccess, isFalse);
      expect(api.accessCalls.map((c) => c.allow), [true, false]);
    });

    test('giving agents access never sends a message', () async {
      api.chatList = [chatOf()];
      await repo.init();
      await repo.setAgentAccess('chat1', true);
      expect(api.sent, isEmpty);
    });
  });

  group('agentContextFor', () {
    test('carries the chat and its newest messages, oldest first, and nothing about credentials', () {
      final chat = chatOf(title: 'Dana');
      final ctx = agentContextFor(chat, 'Telegram', [for (var i = 1; i <= 100; i++) msg('\$$i', 'm$i', ts: i)], latest: 5);
      final list = ctx['messages'] as List;
      expect(list, hasLength(5));
      expect((list.first as Map)['text'], 'm96');
      expect((list.last as Map)['text'], 'm100');
      expect(ctx.toString(), isNot(contains('token')));
    });

    test('only the chosen messages when the person picked some', () {
      final chat = chatOf();
      final ctx = agentContextFor(chat, 'Telegram', [msg(r'$1', 'a'), msg(r'$2', 'b', ts: 2), msg(r'$3', 'c', ts: 3)], only: {r'$2'});
      expect([for (final m in ctx['messages'] as List) (m as Map)['text']], ['b']);
    });

    test('redacted messages are not shown to an agent', () {
      final ctx = agentContextFor(chatOf(), 'Telegram', [msg(r'$1', 'secret', redacted: true), msg(r'$2', 'ok', ts: 2)]);
      expect(ctx.toString(), isNot(contains('secret')));
    });
  });

  group('AgentChatController', () {
    late FakeAgentApi agents;
    late AgentChatController ctl;

    setUp(() {
      agents = FakeAgentApi();
      ctl = AgentChatController(agents, platform: 'telegram', chatId: 'chat1', pollEvery: const Duration(milliseconds: 20));
    });
    tearDown(() => ctl.dispose());

    test('one thread per chat', () => expect(ctl.threadKey, 'messenger:telegram:chat1'));

    test('earlier questions come back as exchanges with their answers', () async {
      agents.history = [
        (role: 'person', text: 'Summarise', at: DateTime(2026, 1, 1)),
        (role: 'agent', text: 'Dana wants the invoice.', at: DateTime(2026, 1, 1)),
      ];
      await ctl.load();
      expect(ctl.exchanges, hasLength(1));
      expect(ctl.exchanges.single.instruction, 'Summarise');
      expect(ctl.exchanges.single.reply, 'Dana wants the invoice.');
      expect(ctl.choices.map((c) => c.id), ['brain', 'a1']);
    });

    test('asking starts a run with the context and follows it until there is an answer', () async {
      await ctl.load();
      final e = await ctl.ask('Summarise', {'messages': <Object>[]}, about: 'the latest 3 messages');
      expect(e, isNotNull);
      expect(agents.started.single['thread_key'], 'messenger:telegram:chat1');
      expect(agents.started.single['instruction'], 'Summarise');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(e!.finished, isTrue);
      expect(e.reply, contains('invoice'));
    });

    test('a question from the agent is shown and the answer is passed back', () async {
      // A run that is waiting keeps returning its question until it is answered.
      for (var i = 0; i < 50; i++) {
        agents.runScript.add({
          'status': 'waiting',
          'question': {'id': 'q1', 'question': 'Which invoice?', 'options': ['March', 'April']},
        });
      }
      await ctl.load();
      final e = (await ctl.ask('Send it', {'messages': <Object>[]}))!;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(e.question, 'Which invoice?');
      expect(e.options, ['March', 'April']);
      await ctl.answer(e, 'March');
      expect(agents.answers, ['run-1/q1/March']);
    });

    test('a failed start is reported and leaves no half-made exchange', () async {
      final failing = _FailingAgents();
      final c = AgentChatController(failing, platform: 'telegram', chatId: 'x');
      await c.ask('hi', {});
      expect(c.error, isNotNull);
      expect(c.exchanges, isEmpty);
      c.dispose();
    });

    test('clearing forgets the thread on the Decillion side too', () async {
      await ctl.load();
      await ctl.ask('Summarise', {'messages': <Object>[]});
      await ctl.clear();
      expect(agents.cleared, ['messenger:telegram:chat1']);
      expect(ctl.exchanges, isEmpty);
    });
  });
}

class _FailingAgents extends FakeAgentApi {
  @override
  Future<({String runId, String status, String agentName})> start({
    required String agent,
    required String instruction,
    required String threadKey,
    required Map<String, dynamic> context,
    bool computer = true,
    bool memory = true,
    String submission = '',
  }) async =>
      throw Exception('Not enough credits');
}
