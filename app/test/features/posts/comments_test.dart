import 'package:buddy/src/domain/models/post.dart';
import 'package:buddy/src/domain/models/profile.dart';
import 'package:buddy/src/features/posts/presentation/comments.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeBuddyService {
  final asked = <String>[];
  bool refuses = false;

  @override
  Future<List<SocialPost>> fetchComments(String postId, {int limit = 50, int offset = 0}) async => [
    SocialPost(id: 'c1', authorId: 'ann', body: 'First', likes: 2, createdAt: DateTime(2026)),
    SocialPost(id: 'c2', authorId: 'ann', body: 'Second', createdAt: DateTime(2026)),
  ];

  @override
  Future<UserProfile> fetchUserProfile(String accountId) async {
    asked.add(accountId);
    return UserProfile(
      id: accountId,
      handle: '$accountId-handle',
      displayName: 'Name of $accountId',
      kind: 'user',
      status: 'active',
    );
  }

  @override
  Future<String> commentPost(String postId, String body) async => 'mine';

  @override
  Future<void> likePost(String postId) => refuses ? Future.error(StateError('refused')) : Future.value();
}

void main() {
  late _Node node;
  late TestApp app;
  List<SocialPost> now() => app.read(commentsProvider('p1')).requireValue;

  setUp(() async {
    node = _Node();
    app = TestApp(node)..signIn();
    app.container.listen(commentsProvider('p1'), (_, _) {});
    await app.read(commentsProvider('p1').future);
    await pumpEventQueue();
  });

  test('who wrote a comment is asked once, however many they wrote', () {
    expect(node.asked, ['ann']);
    expect([for (final c in now()) c.authorName], ['Name of ann', 'Name of ann']);
  });

  test('an own comment stands at the end under the own name', () async {
    await app.read(commentsProvider('p1').notifier).add('Third');
    expect(now().last.body, 'Third');
    expect(now().last.authorName, 'Name of me');
  });

  test('a like shows at once and is taken back when the node refuses', () async {
    final comments = app.read(commentsProvider('p1').notifier);
    final sent = comments.toggleLike(now().first);
    expect(now().first.likes, 3);
    expect(now().first.likedByMe, isTrue);
    await sent;

    node.refuses = true;
    await comments.toggleLike(now()[1]);
    expect(now()[1].likedByMe, isFalse);
    expect(now()[1].likes, 0);
  });
}
