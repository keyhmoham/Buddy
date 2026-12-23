import 'package:buddy/src/data/models/messenger.dart';
import 'package:buddy/src/features/bridges/chat_media_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('a drawer tab lists a chat\'s links and moves on to the next kind', (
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
        home: Scaffold(body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['links'])),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('https://example.com/x'), findsOneWidget);
  });

  testWidgets('a tab of two kinds lists the first, then the second when the first is used up', (t) async {
    final api = FakeMessengerApi();
    LibraryItem link(String id, String url) => LibraryItem(kind: 'links', messageId: id, ts: 1, sender: const BridgedSender(id: '@a', name: 'A'), url: url);
    api.libraryByKind['docs'] = LibraryPage(items: [link('m1', 'https://one.test')], next: '');
    api.libraryByKind['files'] = LibraryPage(items: [link('m2', 'https://two.test')], next: '');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['docs', 'files']))));
    await t.pumpAndSettle();
    expect(find.text('https://one.test'), findsOneWidget);
    expect(find.text('https://two.test'), findsNothing);
    await t.tap(find.text('Load more'));
    await t.pumpAndSettle();
    expect(find.text('https://two.test'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    expect(api.libraryAsked, ['docs', 'files']);
  });

  testWidgets('a kind with nothing shows the empty note', (t) async {
    final api = FakeMessengerApi();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['gif']))));
    await t.pumpAndSettle();
    expect(find.text('Nothing here yet'), findsOneWidget);
  });
}
