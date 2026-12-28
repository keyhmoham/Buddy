import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/shared_file_viewer.dart';
import 'package:buddy/src/features/messengers/presentation/chat/media_view.dart';
import 'package:buddy/src/features/messengers/presentation/chat_media_list.dart';
import 'package:buddy/src/shared/media/video_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('a drawer tab lists a chat\'s links and moves on to the next kind', (t) async {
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
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['links']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('https://example.com/x'), findsOneWidget);
  });

  testWidgets('a tab of two kinds lists the first, then the second when the first is used up', (t) async {
    final api = FakeMessengerApi();
    LibraryItem link(String id, String url) => LibraryItem(
      kind: 'links',
      messageId: id,
      ts: 1,
      sender: const BridgedSender(id: '@a', name: 'A'),
      url: url,
    );
    api.libraryByKind['docs'] = LibraryPage(items: [link('m1', 'https://one.test')], next: '');
    api.libraryByKind['files'] = LibraryPage(items: [link('m2', 'https://two.test')], next: '');
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['docs', 'files']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('https://one.test'), findsOneWidget);
    // The next chunk is asked for by itself: no button to press.
    expect(find.text('https://two.test'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    expect(api.libraryAsked, ['docs', 'files']);
  });

  testWidgets('a chunk that fails is asked again quietly, and small chunks are asked for', (t) async {
    final api = FakeMessengerApi();
    api.libraryFailures = 2;
    api.libraryPage = const LibraryPage(
      items: [
        LibraryItem(
          kind: 'links',
          messageId: 'm1',
          ts: 1,
          sender: BridgedSender(id: '@a', name: 'A'),
          url: 'https://ok.test',
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['links']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('https://ok.test'), findsOneWidget);
    expect(find.textContaining('Try again'), findsNothing);
    expect(api.libraryLimits.every((l) => l <= 30), isTrue);
  });

  testWidgets('a chunk that keeps failing shows why, with a way to try again', (t) async {
    final api = FakeMessengerApi();
    api.libraryFailures = 99;
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['links']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('The network is busy'), findsOneWidget);
    expect(find.textContaining('Try again'), findsOneWidget);
  });

  testWidgets('tapping a grid picture opens the full-screen viewer directly, with no panel between', (t) async {
    final api = FakeMessengerApi();
    api.libraryPage = const LibraryPage(
      items: [
        LibraryItem(
          kind: 'media',
          messageId: 'm1',
          ts: 1,
          sender: BridgedSender(id: '@a', name: 'A'),
          media: BridgedMedia(url: 'mxc://x/1', mime: 'image/png', name: 'cat.png'),
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['media']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(InkWell).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SharedFileViewer), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(MessageMediaView), findsNothing);
  });

  testWidgets('tapping a grid video opens the shared viewer directly, with no card to tap first', (t) async {
    final api = FakeMessengerApi();
    api.libraryPage = const LibraryPage(
      items: [
        LibraryItem(
          kind: 'media',
          messageId: 'm1',
          ts: 1,
          sender: BridgedSender(id: '@a', name: 'A'),
          media: BridgedMedia(url: 'mxc://x/1', mime: 'video/mp4', name: 'clip.mp4'),
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['media']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(InkWell).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SharedFileViewer), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(VideoBubble), findsNothing);
  });

  testWidgets('a kind with nothing shows the empty note', (t) async {
    final api = FakeMessengerApi();
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Scaffold(
            body: ChatMediaList(api: api, chat: chatOf(), kinds: const ['gif']),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Nothing here yet'), findsOneWidget);
  });
}
