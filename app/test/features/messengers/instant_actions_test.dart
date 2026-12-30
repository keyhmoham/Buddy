import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/data/services/messenger_api.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';

import 'fakes.dart';

/// An API whose writes wait until the test lets them through, and can be made to refuse.
class _Slow extends FakeMessengerApi {
  Completer<void> gate = Completer<void>();
  bool refuse = false;

  Future<void> _wait() async {
    await gate.future;
    if (refuse) throw const GatewayException('refused', 'The network said no');
  }

  @override
  Future<void> deleteMessage(String chatId, String eventId) async {
    await _wait();
    await super.deleteMessage(chatId, eventId);
  }

  @override
  Future<void> react(String chatId, String eventId, String key, {required bool on}) async {
    await _wait();
    await super.react(chatId, eventId, key, on: on);
  }

  @override
  Future<void> pinMessage(String chatId, String messageId, {required bool on}) async {
    await _wait();
    await super.pinMessage(chatId, messageId, on: on);
  }

  @override
  Future<void> vote(String chatId, String pollId, List<String> answers) async {
    await _wait();
    await super.vote(chatId, pollId, answers);
  }

  @override
  Future<void> markRead(String chatId) => _wait();

  final asked = <String>[];

  @override
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted}) async {
    asked.add('$chatId $pinned $muted');
    await _wait();
    await super.setChatPrefs(chatId, pinned: pinned, muted: muted);
  }

  @override
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    String txn = '',
    bool silent = false,
    int scheduleAt = 0,
  }) async {
    await _wait();
    return super.send(chatId, text, replyTo: replyTo, editOf: editOf, txn: txn, silent: silent, scheduleAt: scheduleAt);
  }

  @override
  Future<String> sendMedia(
    String chatId,
    Uint8List bytes, {
    required String name,
    required String mime,
    String caption = '',
    String replyTo = '',
    bool voice = false,
    int width = 0,
    int height = 0,
    int durationMs = 0,
    bool silent = false,
    int scheduleAt = 0,
    bool viewOnce = false,
    bool videoNote = false,
  }) async {
    await _wait();
    return super.sendMedia(chatId, bytes, name: name, mime: mime, caption: caption);
  }
}

/// Kept the chats of the last visit.
class _Kept extends FakeMessengerApi implements CachedMessengerReads {
  late final _last = chatList;
  @override
  Future<List<BridgedChat>?> cachedChats() async => _last;
  @override
  Future<HistoryPage?> cachedHistory(String chatId, {int limit = 40}) async => null;
}

BridgedMessage _poll(String id) => BridgedMessage(
  id: id,
  chatId: 'chat1',
  sender: const BridgedSender(id: '@dana', name: 'Dana'),
  kind: 'text',
  body: 'Lunch?',
  ts: 1,
  poll: const BridgedPoll(
    question: 'Lunch?',
    answers: [
      PollAnswer(id: 'a', text: 'Pizza', votes: 1, mine: true),
      PollAnswer(id: 'b', text: 'Sushi'),
    ],
    voters: 1,
  ),
);

void main() {
  late _Slow api;
  late MessengerRepository repo;

  Future<void> open(List<BridgedMessage> messages, {BridgedChat? chat}) async {
    api.chatList = [chat ?? chatOf()];
    api.messages['chat1'] = messages;
    await repo.init();
    await repo.openChat('chat1');
  }

  BridgedMessage shown(String id) => repo.messagesOf('chat1').firstWhere((m) => m.id == id);

  setUp(() {
    api = _Slow();
    repo = MessengerRepository(api);
  });
  tearDown(() => repo.dispose());

  test('a reaction shows before the network answers, and goes if it refuses', () async {
    await open([msg(r'$1', 'hi')]);
    final done = repo.react('chat1', r'$1', '👍', on: true);
    await Future<void>.delayed(Duration.zero);
    expect(shown(r'$1').reactions.single.mine, isTrue);
    api.refuse = true;
    api.gate.complete();
    await expectLater(done, throwsA(isA<GatewayException>()));
    expect(shown(r'$1').reactions, isEmpty);
  });

  test('replacing a reaction swaps it at once and keeps it once the network agrees', () async {
    final m = msg(r'$1', 'hi');
    await open([
      BridgedMessage(
        id: m.id,
        chatId: m.chatId,
        sender: m.sender,
        kind: 'text',
        body: 'hi',
        ts: 1,
        reactions: const [BridgedReaction(key: '👍', count: 1, mine: true)],
      ),
    ]);
    final done = repo.setReaction('chat1', r'$1', '❤️', remove: ['👍']);
    await Future<void>.delayed(Duration.zero);
    expect(shown(r'$1').reactions.map((r) => r.key), ['❤️']);
    api.gate.complete();
    await done;
    expect(shown(r'$1').reactions.map((r) => r.key), ['❤️']);
    expect(api.reactions, ['-👍@\$1', '+❤️@\$1']);
  });

  test('a deleted message is gone at once and comes back if the network refuses', () async {
    await open([msg(r'$1', 'hi', me: true)]);
    final done = repo.deleteMessage('chat1', r'$1');
    await Future<void>.delayed(Duration.zero);
    expect(shown(r'$1').redacted, isTrue);
    api.refuse = true;
    api.gate.complete();
    await expectLater(done, throwsA(isA<GatewayException>()));
    expect(shown(r'$1').redacted, isFalse);
  });

  test('an edit shows the new text at once and the old one returns on refusal', () async {
    await open([msg(r'$1', 'old', me: true)]);
    final done = repo.send('chat1', 'new', editOf: r'$1');
    await Future<void>.delayed(Duration.zero);
    expect(shown(r'$1').body, 'new');
    expect(shown(r'$1').edited, isTrue);
    api.refuse = true;
    api.gate.complete();
    await expectLater(done, throwsA(isA<GatewayException>()));
    expect(shown(r'$1').body, 'old');
  });

  test('a message being sent is the chat\'s preview in the list at once, and the chat moves to the top', () async {
    api.chatList = [chatOf(), chatOf(id: 'chat2', title: 'Other', activity: 5)];
    api.messages['chat1'] = [msg(r'$1', 'hi')];
    await repo.init();
    await repo.openChat('chat1');
    expect(repo.chats.first.id, 'chat2');
    final done = repo.send('chat1', 'on my way');
    await Future<void>.delayed(Duration.zero);
    expect(repo.chats.first.id, 'chat1');
    expect(repo.chats.first.last?.body, 'on my way');
    expect(repo.chats.first.unread, 0);
    api.gate.complete();
    await done;
    expect(repo.chats.first.id, 'chat1');
  });

  test('a message the network refused does not stay in the list', () async {
    await open([msg(r'$1', 'hi')]);
    final done = repo.send('chat1', 'nope');
    await Future<void>.delayed(Duration.zero);
    expect(repo.chats.single.last?.body, 'nope');
    api.refuse = true;
    api.gate.complete();
    await expectLater(done, throwsA(isA<GatewayException>()));
    await Future<void>.delayed(Duration.zero);
    expect(repo.chats.single.last?.body, isNot('nope'));
  });

  test('a pin shows at once', () async {
    await open([msg(r'$1', 'hi')]);
    final done = repo.pinMessage('chat1', r'$1', on: true);
    await Future<void>.delayed(Duration.zero);
    expect(shown(r'$1').pinned, isTrue);
    api.gate.complete();
    await done;
    expect(shown(r'$1').pinned, isTrue);
  });

  test('a vote moves the counts at once', () async {
    await open([_poll(r'$p')]);
    final done = repo.vote('chat1', r'$p', ['b']);
    await Future<void>.delayed(Duration.zero);
    final p = shown(r'$p').poll!;
    expect(p.answers.map((a) => (a.votes, a.mine)), [(0, false), (1, true)]);
    expect(p.voters, 1);
    api.gate.complete();
    await done;
  });

  test('reading a chat clears its badge at once', () async {
    await open([msg(r'$1', 'hi')], chat: chatOf().copyWith(unread: 3));
    // The page says so, once the newest message is on screen.
    expect(repo.chat('chat1')!.unread, 3);
    unawaited(repo.markRead('chat1'));
    expect(repo.chat('chat1')!.unread, 0);
    // The node was not told yet: a list it answers now still counts them.
    api.chatList = [chatOf().copyWith(unread: 3)];
    await repo.refreshChats();
    expect(repo.chat('chat1')!.unread, 0);
    api.gate.complete();
    await pumpEventQueue();
    expect(repo.chat('chat1')!.unread, 0);
  });

  test('a badge comes back when the network could not be told it was read', () async {
    await open([msg(r'$1', 'hi')]);
    api.chatList = [chatOf().copyWith(unread: 3)];
    await repo.refreshChats();
    api.refuse = true;
    final done = repo.markRead('chat1');
    await Future<void>.delayed(Duration.zero);
    expect(repo.chat('chat1')!.unread, 0);
    api.gate.complete();
    await done;
    expect(repo.chat('chat1')!.unread, 3);
  });

  test('a file shows as a bubble while it uploads, and is dropped if it fails', () async {
    await open([msg(r'$1', 'hi')]);
    final done = repo.sendMedia('chat1', Uint8List(3), name: 'cat.png', mime: 'image/png');
    await Future<void>.delayed(Duration.zero);
    expect(repo.messagesOf('chat1').last.body, 'cat.png');
    expect(repo.isUnconfirmed(repo.messagesOf('chat1').last.id), isTrue);
    api.refuse = true;
    api.gate.complete();
    await expectLater(done, throwsA(isA<GatewayException>()));
    expect(repo.messagesOf('chat1').length, 1);
  });

  test('a new message from the live feed updates the chat list: preview, place and badge', () async {
    api.chatList = [chatOf(id: 'a', activity: 1), chatOf(id: 'b', activity: 5)];
    await repo.init();
    repo.applyEvent(
      GatewayEvent(
        'message',
        chatId: 'a',
        message: msg(r'$9', 'news', ts: 9, chat: 'a'),
      ),
    );
    expect(repo.chats.first.id, 'a');
    expect(repo.chats.first.last!.body, 'news');
    expect(repo.chats.first.unread, 1);
    // The person's own message does not count as unread; an old one (history arriving) changes nothing.
    repo.applyEvent(
      GatewayEvent(
        'message',
        chatId: 'a',
        message: msg(r'$10', 'mine', ts: 10, me: true, chat: 'a'),
      ),
    );
    repo.applyEvent(
      GatewayEvent(
        'message',
        chatId: 'a',
        message: msg(r'$3', 'older', ts: 3, chat: 'a'),
      ),
    );
    expect(repo.chats.first.unread, 1);
    expect(repo.chats.first.last!.body, 'mine');
  });

  test('a message from a chat the list lacks reads the list', () async {
    api.chatList = [chatOf(id: 'a')];
    await repo.init();
    api.chatList = [chatOf(id: 'a'), chatOf(id: 'z', activity: 50)];
    repo.applyEvent(
      GatewayEvent(
        'message',
        chatId: 'z',
        message: msg(r'$1', 'hello', chat: 'z'),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(repo.chats.map((c) => c.id), contains('z'));
  });

  test('reading a chat on another device clears its badge here', () async {
    api.chatList = [chatOf().copyWith(unread: 4)];
    await repo.init();
    repo.applyEvent(const GatewayEvent('read_self', chatId: 'chat1'));
    expect(repo.chat('chat1')!.unread, 0);
  });

  group('the chats list', () {
    BridgedChat shownChat() => repo.chat('chat1')!;
    ChatPrefs prefs({bool pinned = false, int at = 0, bool muted = false}) =>
        (pinned: pinned, pinnedAt: at, muted: muted);

    setUp(() async {
      api.chatList = [chatOf().copyWith(unread: 3, last: msg(r'$1', 'hi')), chatOf(id: 'chat2', activity: 9)];
      await repo.init();
    });

    test('a list that was on its way when a chat is pinned does not take the pin back', () async {
      final answer = Completer<void>();
      final old = api.chatList;
      api.onChats = () => answer.future;
      final reading = repo.refreshChats();
      api.gate.complete();
      await repo.pin('chat1', on: true);
      api.chatList = old;
      answer.complete();
      await reading;
      expect(shownChat().pinned, isTrue);
      expect(repo.chats.first.id, 'chat1');
      // One asked for later is believed: it was let go on another device.
      await repo.refreshChats();
      expect(shownChat().pinned, isFalse);
    });

    test('of quick taps the last one wins', () async {
      final all = [repo.pin('chat1', on: true), repo.pin('chat1', on: false), repo.pin('chat1', on: true)];
      expect(shownChat().pinned, isTrue);
      api.gate.complete();
      await Future.wait(all);
      expect(api.asked, ['chat1 true null', 'chat1 true null']);
      expect(shownChat().pinned, isTrue);
    });

    test('a refused pin goes back and leaves the rest of the chat as it is by now', () async {
      final pinning = repo.pin('chat1', on: true);
      repo.applyEvent(GatewayEvent('chat_prefs', chatId: 'chat1', prefs: prefs(muted: true)));
      repo.applyEvent(GatewayEvent('message', chatId: 'chat1', message: msg(r'$9', 'news', ts: 9)));
      expect((shownChat().pinned, shownChat().muted), (true, true));
      api.refuse = true;
      final refused = expectLater(pinning, throwsA(isA<GatewayException>()));
      api.gate.complete();
      await refused;
      expect((shownChat().pinned, shownChat().muted), (false, true));
      expect((shownChat().unread, shownChat().last!.body), (4, 'news'));
    });

    test('a message that arrives while a chat is marked read stays unread', () async {
      final reading = repo.markRead('chat1');
      expect(shownChat().unread, 0);
      repo.applyEvent(GatewayEvent('message', chatId: 'chat1', message: msg(r'$9', 'news', ts: 9)));
      expect(shownChat().unread, 1);
      api.gate.complete();
      await reading;
      expect(shownChat().unread, 1);
    });

    test('a pin, a mute and a read of another device show', () {
      repo.applyEvent(GatewayEvent('chat_prefs', chatId: 'chat1', prefs: prefs(pinned: true, at: 5, muted: true)));
      expect((repo.chats.first.id, repo.chats.first.muted), ('chat1', true));
      repo.applyEvent(const GatewayEvent('read_self', chatId: 'chat1', count: 1));
      expect(shownChat().unread, 1);
    });

    test('the chat pinned last is on top, and a message does not move the pinned ones', () {
      repo
        ..applyEvent(GatewayEvent('chat_prefs', chatId: 'chat1', prefs: prefs(pinned: true, at: 5)))
        ..applyEvent(GatewayEvent('chat_prefs', chatId: 'chat2', prefs: prefs(pinned: true, at: 6)));
      expect(repo.chats.map((c) => c.id), ['chat2', 'chat1']);
      repo.applyEvent(GatewayEvent('message', chatId: 'chat1', message: msg(r'$9', 'news', ts: 99)));
      expect(repo.chats.map((c) => c.id), ['chat2', 'chat1']);
    });

    test('a chat event that leaves out the last message keeps the preview; a clear empties it', () {
      repo.applyEvent(
        GatewayEvent(
          'chat',
          chatId: 'chat1',
          chat: chatOf(title: 'Dana B'),
        ),
      );
      expect((shownChat().title, shownChat().last?.body), ('Dana B', 'hi'));
      repo.applyEvent(
        GatewayEvent('chat', chatId: 'chat1', chat: BridgedChat.fromJson(const {'id': 'chat1', 'cleared': true})),
      );
      expect(shownChat().last, isNull);
    });

    test('a chat that was deleted is back when someone writes in it', () async {
      repo.applyEvent(const GatewayEvent('chat_remove', chatId: 'chat1'));
      expect(repo.chat('chat1'), isNull);
      repo.applyEvent(GatewayEvent('message', chatId: 'chat1', message: msg(r'$9', 'news', ts: 9)));
      await pumpEventQueue();
      expect(repo.chat('chat1'), isNotNull);
    });

    test('a list asked for before a chat was deleted does not bring it back', () async {
      final answer = Completer<void>();
      api.onChats = () => answer.future;
      final reading = repo.refreshChats();
      repo.applyEvent(const GatewayEvent('chat_remove', chatId: 'chat1'));
      answer.complete();
      await reading;
      expect(repo.chat('chat1'), isNull);
    });

    test('an event about a chat of the last visit does not keep the rest of that old copy', () async {
      final kept = _Kept()..chatList = [chatOf().copyWith(unread: 9)];
      final answer = Completer<void>();
      final late = MessengerRepository(kept..onChats = () => answer.future);
      addTearDown(late.dispose);
      final started = late.init();
      await pumpEventQueue();
      expect(late.chat('chat1')!.unread, 9);
      late.applyEvent(GatewayEvent('chat_prefs', chatId: 'chat1', prefs: prefs(muted: true)));
      kept.chatList = [chatOf().copyWith(unread: 1, muted: true)];
      answer.complete();
      await started;
      expect((late.chat('chat1')!.unread, late.chat('chat1')!.muted), (1, true));
    });

    test('chats that tie keep their places', () async {
      api.chatList = [chatOf(id: 'b'), chatOf(id: 'a')];
      await repo.refreshChats();
      final first = repo.chats.map((c) => c.id).toList();
      api.chatList = api.chatList.reversed.toList();
      await repo.refreshChats();
      expect(repo.chats.map((c) => c.id), first);
    });
  });
}
