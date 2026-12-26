
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/features/messengers/presentation/chat/people_names.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';

BridgedMessage _msg(String id, String senderId, String name, {bool me = false}) => BridgedMessage(
      id: id,
      chatId: 'g',
      sender: BridgedSender(id: senderId, name: name, me: me),
      kind: 'text',
      body: 'hi',
      ts: 1,
    );

BridgedChat _chat(String kind, String title) => BridgedChat(id: 'g', platform: 'telegram', title: title, kind: kind, caps: const BridgedCaps(), agentAccess: false, activityAt: 1);

void main() {
  group('names of people in a bridged chat', () {
    test('a sender the network left unnamed is never shown by their id', () {
      final names = bridgedMemberNames([_msg('1', 'u7', ''), _msg('2', 'u8', 'Ann')], _chat('group', 'Team'), 'Someone');
      expect(names, {'u7': 'Someone', 'u8': 'Ann'});
      expect(names.values.any((n) => n.startsWith('u') && n.length < 9 && int.tryParse(n.substring(1)) != null), isFalse);
    });

    test('a later message of the same person gives the name to their unnamed ones', () {
      final names = bridgedMemberNames([_msg('1', 'u7', ''), _msg('2', 'u7', 'Mia Roy')], _chat('group', 'Team'), 'Someone');
      expect(names['u7'], 'Mia Roy');
    });

    test('in a direct chat the other person is the chat title', () {
      expect(bridgedMemberNames([_msg('1', 'u7', '')], _chat('dm', 'Dana'), 'Someone'), {'u7': 'Dana'});
    });

    test('my own messages are not in the map', () {
      expect(bridgedMemberNames([_msg('1', 'u1', 'Me', me: true)], _chat('dm', 'Dana'), 'Someone'), isEmpty);
    });

    test('typing: names stay, an unnamed person is Someone (or the direct chat\'s person), duplicates collapse', () {
      expect(typingNames(['Ann', '', ''], _chat('group', 'Team'), 'Someone'), ['Ann', 'Someone']);
      expect(typingNames([''], _chat('dm', 'Dana'), 'Someone'), ['Dana']);
      expect(typingNames(const [], _chat('dm', 'Dana'), 'Someone'), isEmpty);
    });
  });

  group('typing state of the repository', () {
    late FakeMessengerApi api;
    late MessengerRepository repo;
    setUp(() {
      api = FakeMessengerApi();
      repo = MessengerRepository(api, pollEvery: const Duration(minutes: 5), messagePollEvery: const Duration(minutes: 5), typingTimeout: const Duration(milliseconds: 120));
    });
    tearDown(() => repo.dispose());

    test('a typing line the node never ended goes away by itself', () async {
      var told = 0;
      repo.addListener(() => told++);
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c', typing: ['Ann']));
      expect(repo.typingIn('c'), ['Ann']);
      final before = told;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(repo.typingIn('c'), isEmpty);
      expect(told, greaterThan(before), reason: 'the screen is told, so the line disappears');
    });

    test('a fresh sign keeps the line, and an empty list ends it at once', () async {
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c', typing: ['Ann']));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c', typing: ['Ann']));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(repo.typingIn('c'), ['Ann']);
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c'));
      expect(repo.typingIn('c'), isEmpty);
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c', typing: ['Bo']));
      await Future<void>.delayed(const Duration(milliseconds: 60)); // the first line's old timer must not end this one
      expect(repo.typingIn('c'), ['Bo']);
    });

    test('reset forgets typing and its timers', () async {
      repo.applyEvent(const GatewayEvent('typing', chatId: 'c', typing: ['Ann']));
      repo.reset();
      expect(repo.typingIn('c'), isEmpty);
    });
  });
}
