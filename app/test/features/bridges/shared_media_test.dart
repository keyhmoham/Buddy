import 'package:buddy/src/data/models/messenger.dart';
import 'package:buddy/src/features/bridges/shared_media_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('the shared media page lists a chat\'s links and files by kind', (
    t,
  ) async {
    final api = FakeMessengerApi();
    api.libraryPage = const LibraryPage(
      items: [
        LibraryItem(
          kind: 'links',
          messageId: 'm1',
          ts: 1,
          sender: BridgedSender(id: '@a', name: 'A'),
          url: 'https://example.com/x',
          text: 'look',
        ),
      ],
      counts: {'links': 1, 'media': 0},
    );
    await t.pumpWidget(
      MaterialApp(
        home: SharedMediaPage(api: api, chat: chatOf()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Links'));
    await t.pumpAndSettle();
    expect(find.text('https://example.com/x'), findsOneWidget);
  });
}
