import 'package:buddy/src/domain/models/room_message.dart';
import 'package:buddy/src/domain/models/uploaded_file.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/forward_message_sheet.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

class _Service extends FakeBuddyService {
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

  // A chat with a person is written through the direct-message action.
  @override
  Future<RoomMessage> sendDirectMessage(
    String peer,
    String body, {
    List<String> attachments = const [],
    String replyTo = '',
    bool voice = false,
  }) {
    sent.add((space: FakeBuddyService.directId, room: peer, body: body, files: attachments));
    return super.sendRoomMessage(FakeBuddyService.directId, peer, body, attachments: attachments, replyTo: replyTo);
  }
}

RoomMessage _msg({String body = 'Ship the charts', List<UploadedFile> attachments = const []}) => RoomMessage(
  id: 'm1',
  spaceId: FakeBuddyService.atlasId,
  roomId: 'a1',
  senderId: '00000000000000010000000000000042',
  senderName: 'Maya Chen',
  body: body,
  attachments: attachments,
  createdAt: DateTime.utc(2026, 3, 4, 9),
);

void main() {
  test('forwardedMessageBody attributes the sender and keeps a note', () {
    expect(
      forwardedMessageBody(_msg(), fromName: 'Maya Chen', note: 'FYI'),
      'FYI\n\n_Forwarded from **Maya Chen**_\n\nShip the charts',
    );
    expect(forwardedMessageBody(_msg(body: ''), fromName: ''), '_Forwarded message_');
  });

  testWidgets('Forward in the menu sends the message to chosen chats', (tester) async {
    final service = _Service();
    final message = _msg(
      attachments: const [UploadedFile(id: 'f1', name: 'chart.png', mime: 'image/png', size: 12)],
    );

    await tester.pumpWidget(
      TestApp(service).wrap(
        MaterialApp(
          home: Scaffold(
            body: RoomChat(
              room: 'general',
              messages: [message],
              me: '00000000000000010000000000000001',
              spaceId: FakeBuddyService.atlasId,
              roomId: 'a1',
              bare: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Ship the charts'));
    await tester.pumpAndSettle();
    expect(find.text('Forward'), findsOneWidget);
    await tester.tap(find.text('Forward'));
    await tester.pumpAndSettle();

    expect(find.text('Forward to…'), findsOneWidget);
    // Source Atlas room is excluded; Maya's direct chat is available.
    expect(find.text('Maya Chen'), findsWidgets);
    await tester.tap(find.text('Maya Chen').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Add a message (optional)'), 'Look');
    await tester.tap(find.widgetWithText(FilledButton, 'Forward'));
    await tester.pumpAndSettle();

    expect(service.sent, hasLength(1));
    expect(service.sent.single.space, FakeBuddyService.directId);
    expect(service.sent.single.files, ['f1']);
    expect(service.sent.single.body, contains('Look'));
    expect(service.sent.single.body, contains('Forwarded from'));
    expect(service.sent.single.body, contains('Ship the charts'));
    expect(find.text('Forwarded'), findsOneWidget);
  });

  testWidgets('forward sheet can target a project room', (tester) async {
    final service = _Service();
    await tester.pumpWidget(
      TestApp(service).wrap(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showForwardMessageSheet(
                  context,
                  message: _msg(),
                  fromName: 'Sam',
                  excludeSpaceId: FakeBuddyService.directId,
                  excludeRoomId: 'd1',
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Atlas Collective's general room from the fake chat list.
    expect(find.text('general'), findsOneWidget);
    await tester.tap(find.text('general'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Forward'));
    await tester.pumpAndSettle();

    expect(service.sent.single.space, FakeBuddyService.atlasId);
    expect(service.sent.single.room, 'a1');
    expect(service.sent.single.body, contains('Forwarded from **Sam**'));
  });

  testWidgets('a long message leaves the chats in reach on a phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final message = _msg(body: List.filled(30, 'A long paragraph of a long message.').join('\n\n'));
    await tester.pumpWidget(
      TestApp(_Service()).wrap(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showForwardMessageSheet(context, message: message, fromName: 'Maya'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6 && find.text('Maya Chen').hitTestable().evaluate().isEmpty; i++) {
      await tester.dragFrom(const Offset(180, 450), const Offset(0, -350));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Maya Chen').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('1 selected').hitTestable(), findsOneWidget);
    expect(find.text('Forward').hitTestable(), findsOneWidget);
  });
}
