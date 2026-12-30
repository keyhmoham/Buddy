import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/domain/models/bot.dart';
import 'package:tooti/src/domain/models/chat_summary.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/conversation/domain/addressees.dart';
import 'package:tooti/src/features/conversation/presentation/conversation.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeTootiService {
  /// A node that opens a chat without saying who it is with.
  @override
  Future<ChatSummary> openDirect(String peer) async => ChatSummary(
    spaceId: 'found',
    roomId: peer,
    direct: true,
    peer: ChatPeer(id: peer),
  );

  /// The lists of chats that were read.
  final lists = <String>[];

  @override
  Future<List<ChatSummary>> fetchChats({String kind = '', String query = '', bool includeSaved = false}) async {
    lists.add('direct');
    return const [_ada];
  }

  @override
  Future<List<ChatSummary>> fetchProjectChats() async {
    lists.add('projects');
    return const [_room];
  }

  int reads = 0;
  List<String> typing = const [];
  String working = '';
  Completer<void>? slow;
  List<RoomMessage> messages = [_message('1')];

  @override
  Future<T> fromCache<T>(Future<T> Function() read) => throw StateError('nothing kept');

  @override
  Future<RoomChatPage> fetchRoomChat(String spaceId, String roomId, {DateTime? before, int limit = 60}) async {
    reads++;
    final page = RoomChatPage(messages: messages, typing: typing, working: working);
    await slow?.future;
    return page;
  }

  @override
  Future<RoomChatPage> fetchDirectChat(String peer, {DateTime? before, int limit = 60}) => fetchRoomChat('', peer);
}

RoomMessage _message(String id) => RoomMessage(
  id: id,
  spaceId: 's',
  roomId: 'r',
  senderId: 'ada',
  body: 'Message $id',
  createdAt: DateTime.utc(2026, 1, 1, 0, int.parse(id)),
);

const _room = ChatSummary(spaceId: 's', roomId: 'r', roomName: 'General');
const _ada = ChatSummary(
  spaceId: 'd',
  roomId: 'ada',
  direct: true,
  peer: ChatPeer(id: 'ada', name: 'Ada'),
);

void main() {
  Future<({_Node node, TestApp app, Conversation Function() talk})> open(WidgetTester tester, ChatSummary chat) async {
    final node = _Node(), app = TestApp(node)..signIn();
    final page = app.container.listen(conversationProvider((chat: chat, thread: null)), (_, _) {});
    addTearDown(page.close);
    // With a duration, so that Riverpod's own (zero) timers run too.
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    return (node: node, app: app, talk: page.read);
  }

  testWidgets('who a direct chat is with stays known when the node does not say', (tester) async {
    final (node: _, app: _, :talk) = await open(
      tester,
      const ChatSummary(
        spaceId: '',
        roomId: 'ada',
        direct: true,
        peer: ChatPeer(id: 'ada', name: 'Ada'),
      ),
    );
    expect(talk().chat.spaceId, 'found');
    expect(talk().chat.title, 'Ada');
  });

  testWidgets('a room is read once and again only when the node says it changed', (tester) async {
    final (:node, :app, :talk) = await open(tester, _room);
    expect(talk().waiting, isFalse);
    expect(talk().page.messages, hasLength(1));
    expect(node.reads, 1);

    await tester.pump(const Duration(minutes: 5));
    expect(node.reads, 1, reason: 'nothing changed');

    app.live.deliver(const LiveEvent('room', space: 's', room: 'other'));
    await tester.pump();
    expect(node.reads, 1, reason: 'another room');

    node.messages = [_message('1'), _message('2')];
    app.live.deliver(const LiveEvent('room', space: 's', room: 'r'));
    await tester.pump();
    expect(node.reads, 2);
    expect(talk().page.messages.last.body, 'Message 2');
  });

  testWidgets('who types and who works is shown without asking', (tester) async {
    final (:node, :app, :talk) = await open(tester, _room);
    app.live.deliver(
      const LiveEvent(
        'typing',
        room: 'r',
        data: {
          'accounts': [
            {'id': 'me', 'display_name': 'Me'},
            {'id': 'ada', 'display_name': 'Ada'},
          ],
        },
      ),
    );
    app.live.deliver(
      const LiveEvent(
        'activity',
        room: 'r',
        data: {
          'writers': [LiveWriter(key: 'a', agent: 'Scout', detail: 'reading')],
        },
      ),
    );
    expect(talk().page.typing, ['Ada']);
    expect((talk().page.working, talk().page.workingDetail), ('Scout', 'reading'));

    await tester.pump(const Duration(seconds: 7));
    expect(talk().page.typing, isEmpty, reason: 'the node does not say when someone just stops');
    app.live.deliver(const LiveEvent('activity', room: 'r', data: {'writers': <LiveWriter>[]}));
    expect(talk().page.working, isEmpty);
    expect(node.reads, 1);
  });

  testWidgets('a direct chat hears of itself and of no other', (tester) async {
    final (:node, :app, :talk) = await open(tester, _ada);
    app.live
      ..deliver(const LiveEvent('direct', people: ['me', 'bob']))
      ..deliver(const LiveEvent('direct_typing', id: 'bob', people: ['me'], data: {'typing': true}))
      ..deliver(
        const LiveEvent(
          'answers',
          people: ['me'],
          data: {
            'writers': [LiveWriter(key: 'n')],
          },
        ),
      );
    await tester.pump();
    expect(node.reads, 1);
    expect(talk().page.typing, isEmpty);
    // The person's own notes are "me" alone, and are not this chat.
    expect(talk().page.working, isEmpty);
    app.live
      ..deliver(const LiveEvent('direct', people: ['me', 'ada']))
      ..deliver(const LiveEvent('direct_typing', id: 'ada', people: ['me'], data: {'typing': true}))
      ..deliver(
        const LiveEvent(
          'answers',
          people: ['ada', 'me'],
          data: {
            'writers': [LiveWriter(key: 'n')],
          },
        ),
      );
    expect(talk().page.typing, hasLength(1));
    expect(talk().page.working, 'working');
    await tester.pump();
    expect(node.reads, 2);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('someone who typed when the chat was opened stops typing', (tester) async {
    final (:node, :app, :talk) = await open(tester, _ada);
    node.typing = ['…'];
    app.live.deliver(const LiveEvent('direct', people: ['me', 'ada']));
    await tester.pump();
    expect(talk().page.typing, hasLength(1));
    await tester.pump(const Duration(seconds: 7));
    expect(talk().page.typing, isEmpty);
  });

  testWidgets('an answer that ends while the chat is being read does not stay at work', (tester) async {
    final (:node, :app, :talk) = await open(tester, _ada);
    void answers(List<LiveWriter> writers) =>
        app.live.deliver(LiveEvent('answers', people: const ['ada', 'me'], data: {'writers': writers}));
    answers(const [LiveWriter(key: 'n')]);

    // The read begins while the answer is written and arrives after its end.
    node
      ..working = 'working'
      ..slow = Completer<void>();
    app.live.deliver(const LiveEvent('direct', people: ['me', 'ada']));
    answers(const []);
    node.working = '';
    node.slow!.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(talk().page.working, isEmpty);
    expect(node.reads, 3);
  });

  testWidgets('an agent added as the page closes is no error', (tester) async {
    final node = _Node(), app = TestApp(node)..signIn();
    final provider = conversationProvider((chat: _room, thread: null));
    final page = app.container.listen(provider, (_, _) {});
    await tester.pump(Duration.zero);
    final adding = app
        .read(provider.notifier)
        .addBot(const Bot(id: 'b', name: 'Scout', kind: 'agent', ownerId: '', status: '', vmType: '', accountId: 'a'));
    page.close();
    await tester.pump(Duration.zero);
    await expectLater(adding, completes);
  });

  testWidgets('opening a thread listens to the thread', (tester) async {
    final (:node, :app, :talk) = await open(tester, _room);
    app.container
        .read(conversationProvider((chat: _room, thread: null)).notifier)
        .openThread(const RoomThread(id: 't', title: 'Plan'));
    expect(talk().waiting, isTrue);
    await tester.pump();
    expect((talk().roomId, node.reads), ('t', 2));
    app.live.deliver(const LiveEvent('room', space: 's', room: 'r'));
    await tester.pump();
    expect(node.reads, 2);
    app.live.deliver(const LiveEvent('room', space: 's', room: 't'));
    await tester.pump();
    expect(node.reads, 3);
  });

  group('whom the words of a direct chat are for', () {
    const scout = Bot(id: 'b1', name: 'Scout', kind: 'agent', ownerId: '', status: '', vmType: '', accountId: 'a1');
    const mira = Bot(id: 'b2', name: 'Mira', kind: 'agent', ownerId: '', status: '', vmType: '', accountId: 'a2');
    const to = Addressees(ChatPeer(id: 'a1', kind: 'bot', botId: 'b1'), [scout, mira]);

    test('the agent of the chat is not one of the others', () {
      expect(to.isPeer(scout), isTrue);
      expect(to.othersNamed('@Scout look at this', const ['b1']), isEmpty);
    });

    test('an agent is named by its handle, its bot or its account', () {
      expect(to.othersNamed('ask @mira too', const []), ['b2']);
      expect(to.othersNamed('hello', const ['a2']), ['b2']);
      expect(to.othersNamed('mail me@mirabel.org', const []), isEmpty);
    });

    test('the assistant is named by its own name', () {
      expect(to.assistantNamed('@decillion, help', const []), isTrue);
      expect(to.assistantNamed('decillion helps', const []), isFalse);
    });
  });

  testWidgets('a message that is deleted here goes from the chat and from its row, also unheard', (tester) async {
    for (final (chat, list) in [(_room, 'projects'), (_ada, 'direct')]) {
      final (:node, :app, :talk) = await open(tester, chat);
      node.lists.clear();
      expect(talk().page.messages, hasLength(1));
      node.messages = [];
      final deleting = app.read(conversationProvider((chat: chat, thread: null)).notifier).delete(_message('1'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await deleting;
      expect(talk().page.messages, isEmpty);
      expect(node.lists, [list]);
    }
  });
}
