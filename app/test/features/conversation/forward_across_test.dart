import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/chat_summary.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/domain/models/uploaded_file.dart';
import 'package:tooti/src/features/conversation/forwarding/forward_dispatch.dart';
import 'package:tooti/src/features/conversation/presentation/room_chat_actions.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';
import '../messengers/fakes.dart';

class _Service extends FakeTootiService {
  final sent = <({String space, String room, String body, List<String> files})>[];

  @override
  Future<RoomMessage> sendRoomMessage(
    String spaceId,
    String roomId,
    String body, {
    List<String> mentions = const [],
    List<String> attachments = const [],
    String replyTo = '',
  }) {
    sent.add((space: spaceId, room: roomId, body: body, files: attachments));
    return super.sendRoomMessage(spaceId, roomId, body, mentions: mentions, attachments: attachments, replyTo: replyTo);
  }
}

class _Actions extends ServiceChatActions {
  _Actions(super.service) : super(direct: false, spaceId: 'a', roomId: 'r', peerId: '');

  @override
  Future<Uint8List> mediaBytes(UploadedFile file) async => Uint8List.fromList([1, 2, 3]);
}

ChatSummary _room() =>
    const ChatSummary(spaceId: FakeTootiService.atlasId, roomId: 'a1', roomName: 'general', spaceName: 'Atlas');

RoomMessage _roomMsg(BridgedMessage b) => RoomMessage(
  id: b.id,
  spaceId: '',
  roomId: b.chatId,
  senderId: b.sender.id,
  senderName: b.sender.name,
  body: b.body,
  createdAt: DateTime.fromMillisecondsSinceEpoch(b.ts),
);

void main() {
  late FakeMessengerApi api;
  late MessengerRepository repo;
  late _Service service;

  setUp(() async {
    api = FakeMessengerApi()
      ..chatList = [
        chatOf(id: 'tg1', platform: 'telegram', title: 'Dana', activity: 3),
        chatOf(id: 'wa1', platform: 'whatsapp', title: 'Family', activity: 2),
        chatOf(id: 'tg2', platform: 'telegram', title: 'Team', activity: 1),
      ];
    repo = MessengerRepository(api);
    await repo.refreshChats();
    service = _Service();
  });
  tearDown(() => repo.dispose());

  BridgedChat chat(String id) => repo.chats.firstWhere((c) => c.id == id);

  test('a messenger chat forwards to chats of other networks through the node, once', () async {
    final b = msg(r'$1', 'Send me the invoice', chat: 'tg1');
    final report = await runForward(
      ForwardRequest(
        messages: [_roomMsg(b)],
        targets: [ForwardTarget.messenger(chat('wa1')), ForwardTarget.messenger(chat('tg2'))],
        origin: ForwardOrigin(chat: chat('tg1'), messages: [b]),
        note: 'FYI',
        hideSender: true,
      ),
      service: service,
      messengers: repo,
    );
    expect(report.done, 2);
    expect(report.failed, isEmpty);
    final call = api.manyForwards.single;
    expect(call.chat, 'tg1');
    expect(call.ids, [r'$1']);
    expect(call.targets, ['wa1', 'tg2']);
    expect((call.hide, call.comment), (true, 'FYI'));
  });

  test('a messenger photo goes into a Decillion room as a kept file, led by where it is from', () async {
    final b = msg(
      r'$2',
      'the chart',
      chat: 'tg1',
      kind: 'image',
      media: const BridgedMedia(url: 'media/abc', mime: 'image/png', name: 'c.png'),
    );
    final request = ForwardRequest(
      messages: [_roomMsg(b)],
      targets: [ForwardTarget.room(_room())],
      origin: ForwardOrigin(chat: chat('tg1'), messages: [b]),
    );
    final report = await runForward(request, service: service, messengers: repo);
    expect(report.done, 1);
    expect(api.keptMedia, ['media/abc']);
    expect(service.sent.single.files, ['file-1']);
    expect(service.sent.single.body, contains('Forwarded from **Dana · Telegram**'));
    expect(service.sent.single.body, contains('the chart'));

    final hidden = await runForward(
      ForwardRequest(
        messages: request.messages,
        targets: request.targets,
        origin: request.origin,
        hideSender: true,
      ),
      service: service,
      messengers: repo,
    );
    expect(hidden.done, 1);
    expect(service.sent.last.body, 'the chart');
  });

  test('a Decillion message with a file is written into a messenger chat, file included', () async {
    final m = RoomMessage(
      id: 'm1',
      spaceId: 'a',
      roomId: 'r',
      senderId: 'u',
      senderName: 'Maya',
      body: 'Ship the charts',
      createdAt: DateTime.utc(2026, 1, 1),
      attachments: const [UploadedFile(id: 'f1', name: 'chart.png', mime: 'image/png', size: 3)],
    );
    final report = await runForward(
      ForwardRequest(messages: [m], targets: [ForwardTarget.messenger(chat('wa1'))], names: const {'m1': 'Maya'}),
      service: service,
      messengers: repo,
      actions: _Actions(service),
    );
    expect(report.done, 1);
    expect(api.mediaSent.single.chat, 'wa1');
    expect(api.mediaSent.single.size, 3);
    expect(api.mediaSent.single.caption, allOf(contains('↪ Forwarded from Maya'), contains('Ship the charts')));
    expect(api.sent, isEmpty, reason: 'the words travel as the file\'s caption');
  });

  test('several messages become one Decillion message, each led by its writer when they differ', () {
    final a = msg(r'$1', 'one', chat: 'tg1', name: 'Ali');
    final b = msg(r'$2', 'two', chat: 'tg1', name: 'Sara');
    final body = forwardedBundleBody(
      ForwardRequest(messages: [_roomMsg(a), _roomMsg(b)], targets: const [], note: 'look'),
    );
    expect(body, 'look\n\n_Forwarded message_\n\nAli: one\n\nSara: two');
  });

  test('a chat that fails stays reported and the others still get the message', () async {
    final report = await runForward(
      ForwardRequest(
        messages: [
          RoomMessage(
            id: 'm1',
            spaceId: 'a',
            roomId: 'r',
            senderId: 'u',
            body: 'hi',
            createdAt: DateTime.utc(2026),
          ),
        ],
        targets: [ForwardTarget.messenger(chat('wa1')), ForwardTarget.room(_room())],
      ),
      service: service,
      messengers: repo,
    );
    expect(report.done, 2);
    api.failSend = true;
    final again = await runForward(
      ForwardRequest(
        messages: [
          RoomMessage(id: 'm1', spaceId: 'a', roomId: 'r', senderId: 'u', body: 'hi', createdAt: DateTime.utc(2026)),
        ],
        targets: [ForwardTarget.messenger(chat('wa1')), ForwardTarget.room(_room())],
      ),
      service: service,
      messengers: repo,
    );
    expect((again.done, again.failed.length), (1, 1));
    expect(again.failed.single.target.title, 'Family');
  });

  testWidgets('Select picks several messages and forwards them together', (tester) async {
    final first = RoomMessage(
      id: 'm1',
      spaceId: FakeTootiService.atlasId,
      roomId: 'a1',
      senderId: 'x',
      senderName: 'Maya Chen',
      body: 'first words',
      createdAt: DateTime.utc(2026, 3, 4, 9),
    );
    final second = RoomMessage(
      id: 'm2',
      spaceId: FakeTootiService.atlasId,
      roomId: 'a1',
      senderId: 'x',
      senderName: 'Maya Chen',
      body: 'second words',
      createdAt: DateTime.utc(2026, 3, 4, 9, 1),
    );
    await tester.pumpWidget(
      TestApp(service, messengers: repo).wrap(
        MaterialApp(
          home: Scaffold(
            body: RoomChat(
              room: 'general',
              messages: [first, second],
              me: 'me',
              spaceId: FakeTootiService.atlasId,
              roomId: 'a1',
              bare: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('first words'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('select-m2')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Forward'));
    await tester.pumpAndSettle();
    // The one sheet offers messenger chats beside Decillion's, with a filter by network.
    expect(find.byKey(const ValueKey('forward-filter')), findsOneWidget);
    expect(find.byKey(const ValueKey('forward-to-wa1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forward-to-wa1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Forward · 1'));
    await tester.pumpAndSettle();
    expect(api.sent.map((s) => s.chat), ['wa1', 'wa1']);
    expect(api.sent.first.text, allOf(contains('Forwarded from Maya Chen'), contains('first words')));
    expect(api.sent.last.text, 'second words', reason: 'the "Forwarded from" line leads the run once');
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing, reason: 'selecting ends once it is sent');
  });
}
