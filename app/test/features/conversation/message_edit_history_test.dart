import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/message_edit_history.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

RoomMessage _msg(String id, String body, {DateTime? editedAt}) => RoomMessage(
  id: id,
  spaceId: FakeTootiService.atlasId,
  roomId: 'a1',
  senderId: '00000000000000010000000000000001',
  body: body,
  createdAt: DateTime.utc(2026, 3, 4, 9),
  editedAt: editedAt,
);

void main() {
  testWidgets('edited label opens the history of earlier wording', (tester) async {
    final service = FakeTootiService();
    final key = '${FakeTootiService.atlasId}/a1';
    service.roomMessages[key] = [_msg('m1', 'Final text', editedAt: DateTime.utc(2026, 3, 4, 9, 5))];
    service.messageEdits['m1'] = [
      MessageEditVersion(body: 'Second draft', at: DateTime.utc(2026, 3, 4, 9, 4)),
      MessageEditVersion(body: 'First draft', at: DateTime.utc(2026, 3, 4, 9, 2)),
    ];

    await tester.pumpWidget(
      TestApp(service).wrap(
        MaterialApp(
          home: Scaffold(
            body: RoomChat(
              room: 'general',
              messages: service.roomMessages[key]!,
              me: '00000000000000010000000000000001',
              spaceId: FakeTootiService.atlasId,
              roomId: 'a1',
              bare: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('edited'), findsOneWidget);
    await tester.tap(find.textContaining('edited'));
    await tester.pumpAndSettle();

    expect(find.text('Edit history'), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Final text'), findsWidgets);
    expect(find.text('Second draft'), findsOneWidget);
    expect(find.text('First draft'), findsOneWidget);
    expect(find.text('Original'), findsOneWidget);
  });

  testWidgets('showMessageEditHistory loads versions from the service', (tester) async {
    final service = FakeTootiService();
    final message = _msg('m2', 'Now', editedAt: DateTime.utc(2026, 3, 4, 10));
    service.roomMessages['${FakeTootiService.atlasId}/a1'] = [message];
    service.messageEdits['m2'] = [MessageEditVersion(body: 'Before', at: DateTime.utc(2026, 3, 4, 9))];

    await tester.pumpWidget(
      TestApp(service).wrap(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showMessageEditHistory(context, message: message),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Before'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
  });
}
