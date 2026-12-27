import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/src/domain/models/post.dart';
import 'package:buddy/src/features/feed/presentation/following_feed.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

/// Follows people too, so the Following feed has both of its sources.
class _FollowingFake extends FakeBuddyService {
  final DateTime now = DateTime.now();

  @override
  Future<List<SocialPost>> fetchFeed(
          {bool following = false,
          String? spaceId,
          int limit = 50,
          int offset = 0}) async =>
      following && offset == 0
          ? [
              SocialPost(
                  id: 'f1',
                  authorId: FakeBuddyService.atlasId,
                  body: 'Newest from someone I follow.',
                  createdAt: now.subtract(const Duration(minutes: 1))),
              SocialPost(
                  id: 'f2',
                  authorId: FakeBuddyService.atlasId,
                  body: 'Older from someone I follow.',
                  createdAt: now.subtract(const Duration(minutes: 9))),
            ]
          : const [];
}

void main() {
  test('the Following feed mixes followed and space posts, newest first',
      () async {
    final app = TestApp(_FollowingFake());
    app.container.listen(followingFeedProvider, (_, _) {});
    await app.read(followingFeedProvider.notifier).load();

    final posts = app.read(followingFeedProvider).posts;
    expect(posts.map((p) => p.serverId), ['f1', 'ws1', 'f2']);
    // The space post carries its space's name; the others carry none.
    expect(posts[1].workspace, isNotNull);
    expect(posts[0].workspace, isNull);
  });
}
