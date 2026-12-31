import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/core/network/session_store.dart';
import 'package:tooti/src/data/repositories/chats.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/data/repositories/read_marks.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/domain/models/chat_summary.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/receipt.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/conversation/presentation/conversation.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_summary.dart';
import 'package:tooti/src/shared/widgets/message_ticks.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';
import '../messengers/fakes.dart' as net;

final _noon = DateTime.utc(2026, 3, 4, 12);
DateTime _at(int minute) => _noon.add(Duration(minutes: minute));

RoomMessage _message(int minute, {String from = 'me', String? id}) => RoomMessage(
  id: id ?? 'm$minute',
  spaceId: 's',
  roomId: 'r',
  senderId: from,
  body: 'Message of minute $minute',
  createdAt: _at(minute),
);

LiveEvent _roomRead(String room, int minute) =>
    LiveEvent('read', id: room, data: {'room': room, 'at': _at(minute).toIso8601String()});

LiveEvent _directRead({required String by, required String peer, required int minute}) => LiveEvent(
  'direct',
  id: by,
  people: const ['me', 'ada'],
  data: {
    'read': {'by': by, 'peer': peer, 'at': _at(minute).toIso8601String()},
  },
);

const _room = ChatSummary(spaceId: 's', roomId: 'r', roomName: 'General');
const _ada = ChatSummary(
  spaceId: 'd',
  roomId: 'ada',
  direct: true,
  peer: ChatPeer(id: 'ada', name: 'Ada'),
);

/// Counts what is read, and keeps what is said to be read.
class _Node extends FakeTootiService {
  int reads = 0;
  RoomChatPage page = RoomChatPage(messages: [_message(1), _message(2)]);
  List<ChatSummary> direct = const [];
  final told = <String>[];
  MessageReaders readers = const MessageReaders([]);
  final asked = <String>[];

  @override
  Future<T> fromCache<T>(Future<T> Function() read) => throw StateError('nothing kept');
  @override
  Future<ChatSummary> openDirect(String peer) async => _ada;
  @override
  Future<RoomChatPage> fetchRoomChat(String spaceId, String roomId, {DateTime? before, int limit = 60}) async {
    reads++;
    return page;
  }

  @override
  Future<RoomChatPage> fetchDirectChat(String peer, {DateTime? before, int limit = 60}) => fetchRoomChat('', peer);
  @override
  Future<List<ChatSummary>> fetchChats({String kind = '', String query = '', bool includeSaved = false}) async {
    reads++;
    return direct;
  }

  @override
  Future<List<ChatSummary>> fetchProjectChats() async => const [];
  @override
  Future<void> markDirectRead(String peer, DateTime at) async => told.add('$peer ${at.minute}');
  @override
  Future<void> markSeen(String spaceId, DateTime at, {String room = ''}) async =>
      told.add('$spaceId/$room ${at.minute}');
  @override
  Future<MessageReaders> fetchMessageReaders(String messageId) async {
    asked.add(messageId);
    return readers;
  }
}

void main() {
  final sent = find.byIcon(AppIcons.check), seen = find.byIcon(AppIcons.checkCheck);

  group('how far others have read', () {
    late TestApp app;
    Map<String, int> marks() => app.read(readMarksProvider);

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      app = TestApp(_Node())..signIn();
      marks();
    });

    test('only moves forward, and is one mark for each chat', () {
      final does = app.read(readMarksProvider.notifier)..reach({'a': 5, 'b': 1, '': 9});
      final before = marks();
      expect(before, {'a': 5, 'b': 1});
      does.reach({'a': 4, 'b': 1});
      expect(marks(), same(before), reason: 'nothing that shows it is drawn again');
      does.reach({'a': 6});
      expect(marks(), {'a': 6, 'b': 1});
    });

    test('is heard from rooms and from direct chats, but not the own reading', () {
      app.live
        ..deliver(_roomRead('r', 3))
        ..deliver(_directRead(by: 'ada', peer: 'me', minute: 4))
        ..deliver(_directRead(by: 'me', peer: 'ada', minute: 9))
        ..deliver(const LiveEvent('direct', people: ['me', 'ada']));
      expect(marks(), {'r': Receipt.placeAt(_at(3)), 'ada': Receipt.placeAt(_at(4))});
    });

    test('is of the account that is signed in', () async {
      app.live.deliver(_roomRead('r', 3));
      app.signIn(const Session(accountId: 'you', handle: 'you', token: 'y', privateKey: '', publicKey: ''));
      expect(marks(), isEmpty);
    });
  });

  /// The chat screen alone, with what it was asked for.
  Future<TestApp> screen(
    WidgetTester t, {
    required List<RoomMessage> messages,
    Receipt? Function(RoomMessage m)? receiptOf,
    Future<void> Function()? onRead,
    bool twoPeople = false,
    bool direct = false,
    _Node? node,
    TestApp? on,
  }) async {
    t.view
      ..physicalSize = const Size(500, 700)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final app = on ?? (TestApp(node ?? _Node())..signIn());
    await t.pumpWidget(
      app.wrap(
        MaterialApp(
          home: Scaffold(
            body: RoomChat(
              room: 'General',
              messages: messages,
              me: 'me',
              spaceId: 's',
              roomId: 'r',
              bare: true,
              twoPeople: twoPeople,
              direct: direct,
              receiptOf: receiptOf,
              onRead: onRead,
            ),
          ),
        ),
      ),
    );
    await t.pump();
    return app;
  }

  Receipt inRoom(RoomMessage m) => Receipt(chat: 'r', place: Receipt.placeAt(m.createdAt));

  group('the ticks of a message', () {
    testWidgets('a read turns those it reached, and no message is drawn again', (t) async {
      var drawn = 0;
      final app = await screen(
        t,
        messages: [
          _message(1),
          _message(2),
          _message(3, from: 'ada'),
        ],
        receiptOf: (m) {
          drawn++;
          return inRoom(m);
        },
      );
      expect((sent.evaluate().length, seen.evaluate().length), (2, 0), reason: "none on someone else's message");
      drawn = 0;
      app.live.deliver(_roomRead('r', 1));
      await t.pump();
      expect((sent.evaluate().length, seen.evaluate().length), (1, 1));
      app.live.deliver(_roomRead('other', 9));
      await t.pump();
      expect((sent.evaluate().length, seen.evaluate().length), (1, 1));
      app.live.deliver(_roomRead('r', 2));
      await t.pump();
      expect((sent.evaluate().length, seen.evaluate().length), (0, 2));
      expect(drawn, 0);
    });

    testWidgets('say what they mean, and never more than sent where nobody tells', (t) async {
      final app = await screen(
        t,
        messages: [_message(1), _message(2), _message(3), _message(4)],
        receiptOf: (m) => switch (m.id) {
          'm1' => const Receipt(place: 1, seen: true),
          'm2' => const Receipt(place: 2),
          'm3' => const Receipt(chat: 'r', sending: true),
          _ => null,
        },
      );
      app.read(readMarksProvider.notifier).reach({'r': 1 << 50});
      await t.pump();
      expect((seen.evaluate().length, sent.evaluate().length), (1, 1));
      expect(find.descendant(of: find.byType(MessageTicks), matching: find.byIcon(AppIcons.clock)), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Seen')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Sent')), findsWidgets);
    });
  });

  group('a chat counts as read', () {
    final long = [for (var i = 0; i < 30; i++) _message(i, from: i.isEven ? 'ada' : 'me')];

    testWidgets('once its end is on screen, and once for each new message of someone else', (t) async {
      var told = 0;
      Future<void> onRead() async => told++;
      final app = await screen(t, messages: long, onRead: onRead);
      expect(told, 1);
      await screen(t, messages: long, onRead: onRead, on: app);
      expect(told, 1);
      await screen(t, messages: [...long, _message(40)], onRead: onRead, on: app);
      expect(told, 1, reason: 'the own message');
      await screen(
        t,
        messages: [
          ...long,
          _message(41, from: 'ada'),
        ],
        onRead: onRead,
        on: app,
      );
      expect(told, 2);
    });

    testWidgets('not while something further up is on screen', (t) async {
      var told = 0;
      Future<void> onRead() async => told++;
      final app = await screen(t, messages: long, onRead: onRead);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await t.pump();
      await screen(
        t,
        messages: [
          ...long,
          _message(41, from: 'ada'),
        ],
        onRead: onRead,
        on: app,
      );
      await t.pump();
      expect(told, 1);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(told, 2);
    });

    testWidgets('not while the app is away or another page is on top', (t) async {
      addTearDown(() => t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
      var told = 0;
      Future<void> onRead() async => told++;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      final app = await screen(t, messages: long, onRead: onRead);
      expect(told, 0);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(told, 1);

      unawaited(
        Navigator.of(t.element(find.byType(RoomChat))).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await t.pumpAndSettle();
      await screen(
        t,
        messages: [
          ...long,
          _message(41, from: 'ada'),
        ],
        onRead: onRead,
        on: app,
      );
      await t.pump();
      expect(told, 1);
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await t.pumpAndSettle();
      expect(told, 2);
    });

    testWidgets('again when the node could not be told', (t) async {
      var told = 0;
      final app = await screen(t, messages: long, onRead: () async => ++told == 1 ? throw Exception('offline') : null);
      expect(told, 1);
      await screen(t, messages: long, onRead: () async => ++told, on: app);
      await t.pump();
      expect(told, 2);
    });
  });

  group('a conversation', () {
    Future<({_Node node, TestApp app, Conversation Function() talk, ConversationNotifier does})> open(
      WidgetTester t,
      ChatSummary chat, {
      DateTime? seenAt,
      RoomThread? thread,
    }) async {
      final node = _Node(), app = TestApp(node)..signIn();
      node.page = RoomChatPage(messages: node.page.messages, peerSeenAt: seenAt);
      final provider = conversationProvider((chat: chat, thread: thread));
      final page = app.container.listen(provider, (_, _) {});
      addTearDown(page.close);
      await t.pump(Duration.zero);
      await t.pump(Duration.zero);
      return (node: node, app: app, talk: page.read, does: app.read(provider.notifier));
    }

    testWidgets('a direct chat that the other side read is not read from the node again', (t) async {
      final (:node, :app, :talk, does: _) = await open(t, _ada, seenAt: _at(1));
      final Receipt(:chat, :place) = talk().receiptOf(_message(2))!;
      expect(chat, 'ada');
      expect(app.read(readMarksProvider)['ada'], Receipt.placeAt(_at(1)));
      final reads = node.reads;
      app.live.deliver(_directRead(by: 'ada', peer: 'me', minute: 2));
      await t.pump();
      expect(app.read(readMarksProvider)['ada'], place);
      expect(node.reads, reads);
      app.live.deliver(const LiveEvent('direct', people: ['me', 'ada']));
      await t.pump();
      expect(node.reads, greaterThan(reads), reason: 'something was written');
    });

    testWidgets('reading says which room or thread was read, up to its last message', (t) async {
      final room = await open(t, _room);
      await room.does.markRead();
      expect(room.node.told, ['s/r 2']);
      expect(room.talk().receiptOf(_message(1))!.chat, 'r');

      final direct = await open(t, _ada);
      await direct.does.markRead();
      expect(direct.node.told, ['ada 2']);
    });

    testWidgets('nobody else reads the own notes', (t) async {
      final notes = await open(
        t,
        const ChatSummary(
          spaceId: 'h',
          roomId: 'me',
          direct: true,
          saved: true,
          peer: ChatPeer(id: 'me'),
        ),
      );
      expect(notes.talk().receiptOf(_message(1)), isNull);
    });
  });

  group('the chats list', () {
    test('has a receipt for the own last message only', () {
      Receipt? of(String from, {String? readAt, String peer = 'ada'}) => ChatSummary.fromJson({
        'peer': {'id': peer, 'handle': peer},
        'last': {'from_id': from, 'body': 'hi', 'created_at': _at(2).toIso8601String()},
        'peer_read_at': ?readAt,
      }, me: 'me').lastReceipt;
      expect(of('ada'), isNull);
      expect(of('me', peer: 'me'), isNull, reason: 'a note');
      expect(of('me'), Receipt(chat: 'ada', place: Receipt.placeAt(_at(2))));
      expect(of('me', readAt: _at(1).toIso8601String())!.seen, isFalse);
      expect(of('me', readAt: _at(2).toIso8601String())!.seen, isTrue);
    });

    test('a direct chat read on another device loses its badge without a read; one that goes on is read', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final node = _Node()
        ..direct = [
          ChatSummary(spaceId: 'd', roomId: 'ada', direct: true, peer: _ada.peer, unread: 2, updatedAt: _at(5)),
        ];
      final app = TestApp(node)..signIn();
      app.container.listen(chatsProvider, (_, _) {});
      await pumpEventQueue();
      final reads = node.reads;
      app.live.deliver(_directRead(by: 'ada', peer: 'me', minute: 5));
      await pumpEventQueue();
      expect(app.read(chatsProvider).direct.single.unread, 2);
      app.live.deliver(_directRead(by: 'me', peer: 'ada', minute: 5));
      await pumpEventQueue();
      expect(app.read(chatsProvider).direct.single.unread, 0);
      expect(node.reads, reads);
      app.live.deliver(_directRead(by: 'me', peer: 'ada', minute: 4));
      await pumpEventQueue();
      expect(node.reads, reads + 1, reason: 'the node knows what is left');
    });
  });

  group("a messenger's chat", () {
    const tells = BridgedCaps(readReceipts: true);
    late net.FakeMessengerApi api;
    late MessengerRepository repo;
    var heard = <Map<String, int>>[];

    setUp(() async {
      heard = [];
      api = net.FakeMessengerApi()
        ..readMark = 5
        ..messages['chat1'] = [net.msg(r'$1', 'Hello', ts: 5, me: true), net.msg(r'$2', 'There?', ts: 9, me: true)]
        ..chatList = [net.chatOf(caps: tells, last: net.msg(r'$2', 'There?', ts: 9, me: true))];
      repo = MessengerRepository(api, onRead: heard.add);
      await repo.init();
      await repo.openChat('chat1');
    });
    tearDown(() => repo.dispose());

    test('brings how far it was read; a read that is heard draws nothing by itself', () {
      expect(heard, contains(equals({'chat1': 5})));
      heard.clear();
      var told = 0;
      repo
        ..addListener(() => told++)
        ..applyEvent(const GatewayEvent('read', chatId: 'chat1', mark: 9));
      expect(heard, [
        {'chat1': 9},
      ]);
      expect(told, 0);
    });

    test('a network that tells of single messages marks the one it names', () {
      repo.applyEvent(const GatewayEvent('read', chatId: 'chat1', seen: r'$2'));
      expect(repo.messagesOf('chat1').map((m) => m.seen), [false, true]);
      expect(summaryOfBridged(repo.chat('chat1')!).lastReceipt!.seen, isTrue);
    });

    test('a receipt says that nobody tells where the network does not', () {
      final last = repo.messagesOf('chat1').last;
      expect(last.receipt(tells: true), const Receipt(chat: 'chat1', place: 9));
      expect(last.receipt(tells: false).chat, isEmpty);
    });

    test('a message on its way says so until the network took it', () async {
      final gate = Completer<void>();
      api.sendGate = gate.future;
      final sending = repo.send('chat1', 'On my way');
      await pumpEventQueue();
      expect(repo.messagesOf('chat1').last.sending, isTrue);
      gate.complete();
      await sending;
      expect(repo.messagesOf('chat1').last.sending, isFalse);
    });
  });

  group('who has seen a message', () {
    Future<void> menu(WidgetTester t) async {
      await t.longPress(find.textContaining('Message of minute 1'));
      await t.pumpAndSettle();
    }

    testWidgets('can be asked of an own message in a room', (t) async {
      final node = _Node()
        ..readers = MessageReaders([
          MessageReader(id: 'ada', name: 'Ada', at: DateTime.now()),
          const MessageReader(id: 'max', name: 'Max'),
        ], complete: false);
      await screen(t, messages: [_message(1)], receiptOf: inRoom, node: node);
      await menu(t);
      await t.tap(find.text('Seen by'));
      await t.pumpAndSettle();
      expect(node.asked, ['m1']);
      expect((find.text('Ada').evaluate().length, find.text('Max').evaluate().length), (1, 1));
      expect(find.textContaining('Others may have seen it too'), findsOneWidget);
    });

    testWidgets('says so when nobody has', (t) async {
      await screen(t, messages: [_message(1)], receiptOf: inRoom);
      await menu(t);
      await t.tap(find.text('Seen by'));
      await t.pumpAndSettle();
      expect(find.text('Nobody has seen it yet.'), findsOneWidget);
    });

    testWidgets('is not offered between two people, nor for what others wrote', (t) async {
      await screen(t, messages: [_message(1)], receiptOf: inRoom, direct: true, twoPeople: true);
      await menu(t);
      expect(find.text('Seen by'), findsNothing);
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      await screen(
        t,
        messages: [_message(1, from: 'ada')],
        receiptOf: inRoom,
      );
      await menu(t);
      expect(find.text('Seen by'), findsNothing);
    });
  });
}
