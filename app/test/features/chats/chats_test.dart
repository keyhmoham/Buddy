import 'dart:async';

import 'package:buddy/src/core/live/live_event.dart';
import 'package:buddy/src/domain/models/bot.dart';
import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/features/chats/presentation/chats.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

/// Counts what is asked of the node.
class _Service extends FakeBuddyService {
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
    return List.of(direct);
  }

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
}
