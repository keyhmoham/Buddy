import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

/// The time stands under the text, at the end of the line in the direction the app is read in.
Future<void> _check(
  WidgetTester tester, {
  required TextDirection app,
  required String body,
  required bool timeOnRight,
}) async {
  final service = FakeTootiService();
  await tester.pumpWidget(
    TestApp(service).wrap(
      MaterialApp(
        builder: (context, child) => Directionality(textDirection: app, child: child!),
        home: Scaffold(
          body: RoomChat(
            room: 'general',
            messages: [
              RoomMessage(
                id: 'm1',
                spaceId: FakeTootiService.atlasId,
                roomId: 'a1',
                senderId: '00000000000000010000000000000001',
                body: body,
                createdAt: DateTime.utc(2026, 3, 4, 9, 7),
              ),
            ],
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
  final text = tester.getRect(find.textContaining(body.split(' ').first, findRichText: true).first);
  final time = tester.getCenter(find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')).first);
  expect(time.dy, greaterThan(text.bottom - 1));
  expect(time.dx > text.center.dx, timeOnRight);
}

void main() {
  for (final app in TextDirection.values) {
    for (final body in ['Hello there', 'سلام دوست من']) {
      testWidgets(
        'the time of "$body" in $app',
        (t) => _check(t, app: app, body: body, timeOnRight: app == TextDirection.ltr),
      );
    }
  }
}
