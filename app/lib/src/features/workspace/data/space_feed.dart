import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/paged.dart';
import '../../../data/providers.dart';
import '../../../domain/models/post.dart';

/// The posts of a space, by its id.
final spaceFeedProvider = AsyncNotifierProvider.autoDispose.family<SpaceFeed, Paged<SocialPost>, String>(SpaceFeed.new);

class SpaceFeed extends PagedNotifier<SocialPost> {
  SpaceFeed(this.space);
  final String space;

  static const _pageSize = 20;

  @override
  Object idOf(SocialPost item) => item.id;

  @override
  Future<({List<SocialPost> items, bool more})> read(List<SocialPost> before) async {
    final page = await ref
        .read(tootiServiceProvider)
        .fetchFeed(spaceId: space, limit: _pageSize, offset: before.length);
    return (items: page, more: page.length >= _pageSize);
  }

  Future<void> publish(String text) async {
    await ref.read(tootiServiceProvider).createPost(text, spaceId: space);
    if (ref.mounted) ref.invalidateSelf();
  }

  /// Likes or unlikes a post at once; a failure puts it back.
  Future<void> toggleLike(SocialPost post) async {
    final service = ref.read(tootiServiceProvider);
    final liked = !post.likedByMe;
    change(post.id, (p) => p.withLike(likes: post.likes + (liked ? 1 : -1), likedByMe: liked));
    try {
      await (liked ? service.likePost(post.id) : service.unlikePost(post.id));
    } catch (_) {
      if (ref.mounted) change(post.id, (p) => p.withLike(likes: post.likes, likedByMe: post.likedByMe));
    }
  }

  void change(String id, SocialPost Function(SocialPost) change) =>
      _with((posts) => [for (final p in posts) p.id == id ? change(p) : p]);

  void remove(String id) => _with(
    (posts) => [
      for (final p in posts)
        if (p.id != id) p,
    ],
  );

  void _with(List<SocialPost> Function(List<SocialPost>) change) {
    if (state.value case final now?) state = AsyncData(now.withItems(change(now.items)));
  }
}
