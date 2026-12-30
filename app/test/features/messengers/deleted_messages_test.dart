import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';

import 'fakes.dart';

/// What a network says of a message that is gone: which one, not who wrote it nor when.
GatewayEvent _gone(String id, {String chat = 'a'}) => GatewayEvent(
  'message_update',
  chatId: chat,
  message: BridgedMessage(
    id: id,
    chatId: chat,
    sender: const BridgedSender(id: '', name: ''),
    kind: '',
    body: '',
    ts: 0,
    redacted: true,
  ),
);

/// Refuses to delete, or takes its time.
class _Api extends FakeMessengerApi {
  Completer<void>? deleting;
  int histories = 0, lists = 0;

  @override
  Future<void> deleteMessage(String chatId, String eventId) async {
    await deleting?.future;
    await super.deleteMessage(chatId, eventId);
  }

  @override
  Future<HistoryPage> history(String chatId, {String before = '', int limit = 40}) {
    histories++;
    return super.history(chatId, before: before, limit: limit);
  }

  @override
  Future<List<BridgedChat>> chats() {
    lists++;
    return super.chats();
  }
}

void main() {
  late _Api api;
  late MessengerRepository repo;

  final hi = msg('1', 'hi', ts: 10, chat: 'a'),
      mine = msg('2', 'mine', ts: 20, me: true, chat: 'a'),
      third = msg('3', 'third', ts: 30, chat: 'a'),
      fourth = msg('4', 'fourth', ts: 40, chat: 'a');

  setUp(() async {
    api = _Api()
      ..chatList = [
        chatOf(id: 'a', activity: 40, last: fourth).copyWith(unread: 2),
        chatOf(
          id: 'b',
          title: 'Bo',
          activity: 25,
          last: msg('9', 'hello', ts: 25, chat: 'b'),
        ),
      ]
      ..messages['a'] = [hi, mine, third, fourth];
    repo = MessengerRepository(api);
    await repo.init();
  });
  tearDown(() => repo.dispose());

  void row(String? last, {required int at, required int unread}) {
    final c = repo.chat('a')!;
    expect((c.last?.body, c.activityAt, c.unread), (last, at, unread));
  }

  test('the row of an open chat says what is left of it, at once and in its place', () async {
    await repo.openChat('a');
    api.histories = 0;
    row('fourth', at: 40, unread: 2);
    repo.applyEvent(_gone('4'));
    row('third', at: 30, unread: 1);
    expect(repo.chats.map((c) => c.id), ['a', 'b']);
    repo.applyEvent(_gone('4')); // told twice
    row('third', at: 30, unread: 1);
    repo.applyEvent(_gone('1')); // read long ago
    row('third', at: 30, unread: 1);
    repo.applyEvent(_gone('3'));
    row('mine', at: 20, unread: 0);
    expect(repo.chats.map((c) => c.id), ['b', 'a']);
    expect(api.histories, 0, reason: 'all of it was known');
    // In the chat each stays where it was, as a deleted one.
    expect(repo.messagesOf('a').map((m) => (m.id, m.redacted, m.ts)), [
      ('1', true, 10),
      ('2', false, 20),
      ('3', true, 30),
      ('4', true, 40),
    ]);
  });

  test('an older unread message that is deleted leaves the preview and is no longer counted', () async {
    await repo.openChat('a');
    repo.applyEvent(_gone('3'));
    row('fourth', at: 40, unread: 1);
  });

  test('of a chat that was never opened the newest message that is left is asked for', () async {
    api.messages['a'] = [hi, mine, third];
    repo.applyEvent(_gone('4'));
    await pumpEventQueue();
    row('third', at: 30, unread: 1);
    expect(repo.messagesOf('a'), isEmpty);
    expect(api.histories, 1);

    // One that is not the last can be an unread one or not: the node knows.
    api.lists = 0;
    api.chatList = [chatOf(id: 'a', activity: 30, last: third)];
    repo.applyEvent(_gone('2'));
    await pumpEventQueue();
    expect(api.lists, 1);
    row('third', at: 30, unread: 0);
  });

  test('a chat whose only message was deleted shows none', () async {
    api.messages['a'] = [];
    repo.applyEvent(_gone('4'));
    await pumpEventQueue();
    row(null, at: 40, unread: 1);
  });

  test('a message written while what is left is asked for is the last one', () async {
    final gate = Completer<void>();
    api
      ..historyGate = gate.future
      ..messages['a'] = [hi, mine, third];
    repo
      ..applyEvent(_gone('4'))
      ..applyEvent(
        GatewayEvent(
          'message',
          chatId: 'a',
          message: msg('5', 'fifth', ts: 50, chat: 'a'),
        ),
      );
    gate.complete();
    await pumpEventQueue();
    row('fifth', at: 50, unread: 2);
  });

  test('what the person deletes is gone from the row at once, and back when the network refuses', () async {
    api.chatList = [chatOf(id: 'a', activity: 20, last: mine)];
    api.messages['a'] = [hi, mine];
    await repo.refreshChats();
    await repo.openChat('a');

    final refused = api.deleting = Completer<void>();
    final asked = repo.deleteMessage('a', '2');
    row('hi', at: 10, unread: 0);
    refused.completeError(const GatewayException('too_old', 'too old to delete'));
    await expectLater(asked, throwsA(isA<GatewayException>()));
    row('mine', at: 20, unread: 0);

    api.deleting = null;
    await repo.deleteMessage('a', '2');
    // Neither the list nor the chat, read before the network had it, brings it back.
    await repo.refreshChats();
    await pumpEventQueue();
    row('hi', at: 10, unread: 0);
    expect(repo.messagesOf('a').last.redacted, isTrue);
    repo.applyEvent(_gone('2'));
    row('hi', at: 10, unread: 0);
  });

  test('an edit shows in the row at once', () async {
    api.chatList = [chatOf(id: 'a', activity: 20, last: mine)];
    await repo.refreshChats();
    api.sendGate = Completer<void>().future;
    unawaited(repo.send('a', 'changed', editOf: '2'));
    row('changed', at: 20, unread: 0);
  });
}
