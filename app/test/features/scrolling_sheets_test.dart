// On a phone the title of a sheet scrolls away with what it is for.
import 'dart:convert';
import 'dart:typed_data';

import 'package:buddy/src/design/widgets/app_sheet.dart';
import 'package:buddy/src/domain/models/post.dart';
import 'package:buddy/src/features/files/presentation/file_viewer.dart';
import 'package:buddy/src/features/posts/domain/feed_post_mapper.dart';
import 'package:buddy/src/features/posts/presentation/comments_sheet.dart';
import 'package:buddy/src/features/workspace/presentation/workspace_explore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_buddy_service.dart';
import '../support/test_app.dart';

SocialPost _post(String id, String body) =>
    SocialPost(id: id, authorId: 'ann-ann-ann-ann', body: body, authorName: 'Ann', createdAt: DateTime(2026));

class _Node extends FakeBuddyService {
  @override
  Future<List<SocialPost>> fetchComments(String postId, {int limit = 50, int offset = 0}) async => [
    for (var i = 0; i < 30; i++) _post('comment-comment-$i', 'Comment $i'),
  ];
}

Future<void> _open(WidgetTester tester, void Function(BuildContext context) open) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    (TestApp(_Node())..signIn()).wrap(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => open(context), child: const Text('Open')),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _swipe(WidgetTester tester, double by) async {
  await tester.dragFrom(const Offset(180, 320), Offset(0, by));
  await tester.pumpAndSettle();
}

void main() {
  final close = find.byTooltip('Close');

  testWidgets('the comments, with the field to write in kept', (tester) async {
    await _open(tester, (c) => showCommentsSheet(c, feedPostFromServer(_post('post-post-post-1', 'The post'))));
    expect(close.hitTestable(), findsOneWidget);
    await _swipe(tester, -400);
    await _swipe(tester, -400);
    expect(close.hitTestable(), findsNothing);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    await _swipe(tester, 1200);
    expect(close.hitTestable(), findsOneWidget);
  });

  testWidgets('a file, and its bar is back at the top', (tester) async {
    final file = Uint8List.fromList(utf8.encode(List.generate(200, (i) => 'line $i').join('\n')));
    await _open(
      tester,
      (c) => showAppSheet<void>(
        c,
        WorkspaceFileViewer(path: 'notes.txt', read: () async => file, onClose: () {}),
        heightFactor: .94,
      ),
    );
    expect(close.hitTestable(), findsOneWidget);
    await _swipe(tester, -400);
    await _swipe(tester, -400);
    expect(close.hitTestable(), findsNothing);
    await _swipe(tester, 1200);
    expect(close.hitTestable(), findsOneWidget);
  });

  testWidgets('a post found by search', (tester) async {
    await _open(
      tester,
      (c) => showExplorePost(c, _post('post-post-post-1', List.filled(60, 'A paragraph.').join('\n\n'))),
    );
    expect(close.hitTestable(), findsOneWidget);
    await _swipe(tester, -400);
    await _swipe(tester, -400);
    expect(close.hitTestable(), findsNothing);
  });
}
