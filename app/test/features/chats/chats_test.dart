import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/data/repositories/chats.dart';
import 'package:tooti/src/domain/models/bot.dart';
import 'package:tooti/src/domain/models/chat_summary.dart';
import 'package:tooti/src/features/conversation/presentation/conversation.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

/// Counts what is asked of the node.
class _Service extends FakeTootiService {
  final asked = <String>[];
  bool refuses = false;
  Map<String, dynamic> prefs = const {};

  static const dana = ChatPeer(id: 'dana', name: 'Dana');
  List<ChatSummary> direct = [
    const ChatSummary(spaceId: 'dm', roomId: 'dana', direct: true, peer: dana, lastBody: 'hi'),
  ];

  @override
  Future<List<ChatSummary>> fetchChats({String kind = '', String query = '', bool includeSaved = false}) async {
    asked.add('direct');
    if (refuses) throw Exception('offline');
    final answer = List.of(direct);
    await reading;
    return answer;
  }

  /// When set, an answer that was made waits for it on its way.
  Future<void>? reading;

  /// What the node is asked to change, each held until [sending] is done.
  final sent = <String>[];
  Future<void>? sending;

  Future<void> _take(String what, ChatSummary Function(ChatSummary c)? change) async {
    sent.add(what);
    await sending;
    if (refuses) throw Exception('refused');
    direct = [for (final c in direct) ?change?.call(c)];
  }

  @override
  Future<void> setPinned(ChatSummary chat, bool pinned) =>
      _take('pin ${chat.id} $pinned', (c) => c.copyWith(pinnedAt: pinned ? DateTime(2026) : null, clearPin: !pinned));

  @override
  Future<void> markChatRead(ChatSummary chat, DateTime until, {String room = ''}) =>
      _take('read ${chat.id}', (c) => c.copyWith(unread: 0));

  @override
  Future<void> clearChat(String peer) => _take('delete $peer', null);

  @override
  Future<List<ChatSummary>> fetchProjectChats() async {
    asked.add('projects');
    return const [ChatSummary(spaceId: 's1', roomId: 'r1', spaceName: 'Atlas', roomName: 'Atlas')];
  }

  @override
  Future<List<Bot>> fetchBots({int limit = 100, int offset = 0}) async {
    asked.add('bots');
    return const [];
  }

  @override
  Future<Map<String, dynamic>> notifyPrefs() async {
    asked.add('muted');
    return prefs;
  }

  @override
  Future<void> setMuted(ChatSummary chat, bool muted) async {
    if (refuses) throw Exception('refused');
    prefs = {
      'muted_spaces': [if (muted) chat.spaceId],
    };
  }
}

/// Tells the projects later than the direct chats.
class _Slow extends _Service {
  final projects = Completer<List<ChatSummary>>();
  @override
  Future<T> fromCache<T>(Future<T> Function() read) => throw StateError('nothing kept');
  @override
  Future<List<ChatSummary>> fetchProjectChats() => projects.future;
}

void main() {
  test('the list is not called empty while a part of it is still being read', () async {
    final service = _Slow()..direct = [];
    final app = TestApp(service)..signIn();
    app.container.listen(chatsProvider, (_, _) {});
    await pumpEventQueue();
    expect(app.read(chatsProvider).loading, isTrue);
    service.projects.complete(const [ChatSummary(spaceId: 's1', roomId: 'r1', spaceName: 'Atlas')]);
    await pumpEventQueue();
    expect(app.read(chatsProvider).loading, isFalse);
    expect(app.read(chatsProvider).all, hasLength(1));
  });

  late _Service service;
  late TestApp app;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    service = _Service();
    app = TestApp(service)..signIn();
    app.container.listen(chatsProvider, (_, _) {});
    await pumpEventQueue();
  });

  Chats chats() => app.read(chatsProvider);

  test('each part is read once, and again only when the node says that it changed', () async {
    expect(chats().loading, isFalse);
    expect(chats().all.map((c) => c.spaceId), ['dm', 's1']);
    service.asked.clear();

    app.live.deliver(const LiveEvent('direct', people: ['me', 'dana']));
    await pumpEventQueue();
    expect(service.asked, ['direct']);

    service.asked.clear();
    app.live.deliver(const LiveEvent('room', space: 's1', room: 'r1'));
    await pumpEventQueue();
    expect(service.asked, ['projects']);
  });

  test('typing and an answer being written are shown without asking', () async {
    service.asked.clear();
    app.live.deliver(const LiveEvent('direct_typing', id: 'dana', people: ['me'], data: {'typing': true}));
    expect(chats().direct.single.typing, isTrue);
    app.live.deliver(const LiveEvent('direct_typing', id: 'dana', people: ['me'], data: {'typing': false}));
    expect(chats().direct.single.typing, isFalse);

    app.live.deliver(
      const LiveEvent(
        'answers',
        people: ['me', 'dana'],
        data: {
          'writers': [LiveWriter(key: 'x')],
        },
      ),
    );
    expect(chats().direct.single.working, isTrue);
    app.live.deliver(const LiveEvent('answers', people: ['me', 'dana'], data: {'writers': <Object>[]}));
    expect(chats().direct.single.working, isFalse);
    expect(service.asked, isEmpty);
  });

  test('the same answer changes nothing, so no row is built again', () async {
    final before = chats().direct.single;
    app.live.deliver(const LiveEvent('direct'));
    await pumpEventQueue();
    expect(chats().direct.single, same(before));
  });

  test('a mute shows at once and goes back when the node refuses it', () async {
    final atlas = chats().projects.single;
    final muting = app.read(chatsProvider.notifier).mute(atlas, muted: true);
    expect(chats().all.last.muted, isTrue);
    await muting;
    expect(chats().all.last.muted, isTrue);

    service.refuses = true;
    await expectLater(app.read(chatsProvider.notifier).mute(atlas, muted: false), throwsException);
    expect(chats().all.last.muted, isTrue);
  });

  test('a failed read keeps the list that is there', () async {
    service.refuses = true;
    app.live.deliver(const LiveEvent('direct'));
    await pumpEventQueue();
    expect(chats().all, hasLength(2));
    expect(chats().error, isNull);
  });

  test('an agent at work shows on its chat only', () async {
    service.direct = [
      ...service.direct,
      const ChatSummary(
        spaceId: 'n',
        roomId: 'me',
        direct: true,
        peer: ChatPeer(id: 'me', name: 'Notes'),
      ),
    ];
    await app.read(chatsProvider.notifier).refresh();
    app.live.deliver(
      const LiveEvent(
        'answers',
        people: ['dana', 'me'],
        data: {
          'writers': [LiveWriter(key: 'n')],
        },
      ),
    );
    expect({for (final c in chats().direct) c.roomId: c.working}, {'dana': true, 'me': false});
  });

  group('what the person does to a chat', () {
    late ChatSummary dana;
    ChatsNotifier does() => app.read(chatsProvider.notifier);
    ChatSummary? shown() => chats().of('dana');

    setUp(() async {
      service.direct = [service.direct.single.copyWith(unread: 3)];
      await does().refresh();
      dana = shown()!;
      expect(dana.unread, 3);
    });

    test('a list that was on its way when a chat is pinned does not take the pin back', () async {
      final reading = Completer<void>();
      service.reading = reading.future;
      final refreshed = does().refresh();
      await pumpEventQueue();
      final seen = <bool>[];
      app.container.listen(chatsProvider, (_, now) => seen.add(now.of('dana')!.pinned));
      await does().pin(dana, pinned: true);
      service.reading = null;
      // The old list arrives after the node agreed to the pin.
      reading.complete();
      await pumpEventQueue();
      expect(seen, isNot(contains(false)));
      await refreshed;
      expect(shown()!.pinned, isTrue);
      expect(seen, isNot(contains(false)));
    });

    test('of quick taps the last one wins, sent one after the other', () async {
      final sending = Completer<void>();
      service.sending = sending.future;
      final all = [
        does().pin(dana, pinned: true),
        does().pin(dana, pinned: false),
        does().pin(dana, pinned: true),
        does().pin(dana, pinned: false),
      ];
      expect(shown()!.pinned, isFalse);
      expect(service.sent, ['pin dana true']);
      sending.complete();
      await Future.wait(all);
      expect(service.sent, ['pin dana true', 'pin dana false']);
      expect(shown()!.pinned, isFalse);
    });

    test('a refused pin goes back, and leaves a mute made meanwhile alone', () async {
      final sending = Completer<void>();
      service.sending = sending.future;
      final pinning = does().pin(dana, pinned: true);
      expect(shown()!.pinned, isTrue);
      await does().mute(dana, muted: true);
      service.refuses = true;
      final refused = expectLater(pinning, throwsException);
      sending.complete();
      await refused;
      expect((shown()!.pinned, shown()!.muted), (false, true));
    });

    test('a chat marked read has no badge at once, and has it again when the node refuses', () async {
      final sending = Completer<void>();
      service.sending = sending.future;
      final reading = does().markRead(dana);
      expect(shown()!.unread, 0);
      service.refuses = true;
      final refused = expectLater(reading, throwsException);
      sending.complete();
      await refused;
      expect(shown()!.unread, 3);
      service.refuses = false;
      await does().markRead(shown()!);
      expect(shown()!.unread, 0);
    });

    test('a deleted chat is gone at once, and is back when the node refuses', () async {
      final sending = Completer<void>();
      service.sending = sending.future;
      final deleting = does().delete(dana);
      expect(shown(), isNull);
      service.refuses = true;
      final refused = expectLater(deleting, throwsException);
      sending.complete();
      await refused;
      expect(shown(), isNotNull);
    });

    test('an open chat shows the pin and the mute of the list', () async {
      app.container.listen(conversationProvider((chat: dana, thread: null)), (_, _) {});
      ChatSummary open() => app.read(conversationProvider((chat: dana, thread: null))).chat;
      await pumpEventQueue();
      await does().pin(shown()!, pinned: true);
      await does().mute(shown()!, muted: true);
      expect((open().pinned, open().muted), (true, true));
      await app.read(conversationProvider((chat: dana, thread: null)).notifier).pin(false);
      expect((open().pinned, shown()!.pinned), (false, false));
      // Made on another device.
      service.direct = [service.direct.single.copyWith(pinnedAt: DateTime(2026))];
      app.live.deliver(const LiveEvent('direct'));
      await pumpEventQueue();
      expect(open().pinned, isTrue);
    });
  });
}
