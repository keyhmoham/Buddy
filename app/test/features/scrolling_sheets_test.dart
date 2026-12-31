// On a phone the title of a sheet scrolls away with what it is for.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/post.dart';
import 'package:tooti/src/features/posts/domain/feed_post_mapper.dart';
import 'package:tooti/src/features/posts/presentation/comments_sheet.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';
import 'package:tooti/src/shared/navigation/app_routes.dart';

import '../fake_tooti_service.dart';
import '../support/test_app.dart';

SocialPost _post(String id, String body) =>
    SocialPost(id: id, authorId: 'ann-ann-ann-ann', body: body, authorName: 'Ann', createdAt: DateTime(2026));

class _Node extends FakeTootiService {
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

  testWidgets('a post found by search', (tester) async {
    await _open(
      tester,
      (c) => AppRoutes.current.open(
        c,
        AppPaths.post('post-post-post-1'),
        known: _post('post-post-post-1', List.filled(60, 'A paragraph.').join('\n\n')),
      ),
    );
    expect(close.hitTestable(), findsOneWidget);
    await _swipe(tester, -400);
    await _swipe(tester, -400);
    expect(close.hitTestable(), findsNothing);
  });
}
