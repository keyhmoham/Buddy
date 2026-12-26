import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import 'package:buddy/src/domain/models/room_message.dart';

/// The time ends the message's own text: right of an English message, left of a Persian one, in either app direction.
Future<void> _check(WidgetTester tester, {required TextDirection app, required String body, required bool timeOnRight}) async {
  final service = FakeBuddyService();
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => Directionality(textDirection: app, child: child!),
    home: Scaffold(
      body: RoomChat(
        room: 'general',
        messages: [
          RoomMessage(
            id: 'm1',
            spaceId: FakeBuddyService.atlasId,
            roomId: 'a1',
            senderId: '00000000000000010000000000000001',
            body: body,
            createdAt: DateTime.utc(2026, 3, 4, 9, 7),
          ),
        ],
        me: '00000000000000010000000000000001',
        dependencies: AppDependencies.withService(service),
        spaceId: FakeBuddyService.atlasId,
        roomId: 'a1',
        bare: true,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  final text = tester.getRect(find.textContaining(body.split(' ').first, findRichText: true).first);
  final time = tester.getCenter(find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')).first);
  expect(time.dx > text.center.dx, timeOnRight);
}

void main() {
  for (final app in TextDirection.values) {
    testWidgets('English message: time on the right in $app app', (t) => _check(t, app: app, body: 'Hello there', timeOnRight: true));
    testWidgets('Persian message: time on the left in $app app', (t) => _check(t, app: app, body: 'سلام دوست من', timeOnRight: false));
  }
}
