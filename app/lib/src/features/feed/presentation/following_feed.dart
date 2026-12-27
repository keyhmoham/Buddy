import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';
import '../../posts/domain/feed_post_mapper.dart';

part 'following_feed.freezed.dart';

/// What has been read of one list of posts, which is paged on its own.
@freezed
abstract class FeedSource with _$FeedSource {
  const factory FeedSource({
    @Default([]) List<SocialPost> posts,

    /// How many the node has sent: where the next page starts.
    @Default(0) int read,
    @Default(true) bool more,
  }) = _FeedSource;

  const FeedSource._();

  FeedSource withPage(List<SocialPost> page, int size) =>
      FeedSource(posts: [...posts, ...page], read: read + page.length, more: page.length >= size);
}

/// The Following feed: posts of the people and agents the person follows,
/// mixed with those of their spaces.
@freezed
abstract class FollowingFeed with _$FollowingFeed {
  const factory FollowingFeed({
    @Default(FeedSource()) FeedSource followed,
    @Default(FeedSource()) FeedSource spaces,
    @Default({}) Map<String, String> spaceNames,
    @Default(false) bool loading,
    @Default(false) bool loadingMore,
  }) = _FollowingFeed;

  const FollowingFeed._();

  bool get hasMore => followed.more || spaces.more;

  /// The posts, newest first. The list stops at the oldest post that every
  /// source with more to come has reached: older ones of one source appear
  /// once the other's next page is there, which keeps the order right.
  List<SocialPost> get records {
    DateTime? cutoff;
    for (final s in [followed, spaces]) {
      if (!s.more || s.posts.isEmpty) continue;
      final last = s.posts.last.createdAt;
      if (cutoff == null || last.isAfter(cutoff)) cutoff = last;
    }
    final byId = {
      for (final p in [...followed.posts, ...spaces.posts]) p.id: p,
    };
    return [
      for (final p in byId.values)
        if (cutoff == null || !p.createdAt.isBefore(cutoff)) p,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// [records] as cards.
  List<FeedPost> get posts => [for (final p in records) feedPostFromServer(p, workspace: spaceNames[p.spaceId])];

  /// The feed with [change] made to the posts of both sources.
  FollowingFeed changed(List<SocialPost> Function(List<SocialPost>) change) => copyWith(
    followed: followed.copyWith(posts: change(followed.posts)),
    spaces: spaces.copyWith(posts: change(spaces.posts)),
  );

  FollowingFeed withPost(String id, SocialPost Function(SocialPost) change) =>
      changed((posts) => [for (final p in posts) p.id == id ? change(p) : p]);
}

class FollowingFeedNotifier extends Notifier<FollowingFeed> {
  static const pageSize = 20;

  BuddyService get _service => ref.read(buddyServiceProvider);

  @override
  FollowingFeed build() {
    ref.watch(accountIdProvider);
    unawaited(Future.microtask(load));
    return const FollowingFeed(loading: true);
  }

  /// Reads the first pages again.
  Future<void> load() async {
    if (!ref.mounted) return;
    state = state.copyWith(loading: true);
    try {
      final (followed, spaces, mine) = await (
        _service.fetchFeed(following: true, limit: pageSize),
        _service.fetchSpacesFeed(limit: pageSize),
        ref.read(mySpacesProvider.future),
      ).wait;
      if (!ref.mounted) return;
      state = FollowingFeed(
        followed: const FeedSource().withPage(followed, pageSize),
        spaces: const FeedSource().withPage(spaces, pageSize),
        spaceNames: {for (final s in mine) s.id: s.name},
      );
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loading: false);
    }
  }

  /// Reads the next page of each source that has one.
  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true);
    try {
      final FollowingFeed(:followed, :spaces) = state;
      final (a, b) = await (
        _next(followed, (offset) => _service.fetchFeed(following: true, limit: pageSize, offset: offset)),
        _next(spaces, (offset) => _service.fetchSpacesFeed(limit: pageSize, offset: offset)),
      ).wait;
      if (!ref.mounted) return;
      state = state.copyWith(
        followed: a == null ? state.followed : state.followed.withPage(a, pageSize),
        spaces: b == null ? state.spaces : state.spaces.withPage(b, pageSize),
        loadingMore: false,
      );
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loadingMore: false);
    }
  }

  static Future<List<SocialPost>?> _next(FeedSource s, Future<List<SocialPost>> Function(int offset) read) async =>
      s.more ? await read(s.read) : null;

  /// Publishes a post; returns its id, or null when that failed.
  Future<String?> publish(String body) async {
    try {
      final post = await _service.createPost(body);
      await load();
      return post.id;
    } catch (_) {
      return null;
    }
  }

  /// Likes or unlikes a post at once and tells the node; a failure puts it
  /// back.
  Future<void> toggleLike(String postId, bool liked) async {
    state = state.withPost(postId, (p) => _liked(p, !liked));
    try {
      await (liked ? _service.unlikePost(postId) : _service.likePost(postId));
    } catch (_) {
      if (ref.mounted) state = state.withPost(postId, (p) => _liked(p, liked));
    }
  }

  static SocialPost _liked(SocialPost p, bool liked) => p.likedByMe == liked
      ? p
      : p.withLike(likes: liked ? p.likes + 1 : (p.likes > 0 ? p.likes - 1 : 0), likedByMe: liked);

  /// Shows the new [body] of a post its author edited.
  void edited(String postId, String body) =>
      state = state.withPost(postId, (p) => p.copyWith(body: body, editedAt: DateTime.now()));

  /// Drops a post its author deleted.
  void deleted(String postId) => state = state.changed(
    (posts) => [
      for (final p in posts)
        if (p.id != postId) p,
    ],
  );
}

final followingFeedProvider = NotifierProvider.autoDispose<FollowingFeedNotifier, FollowingFeed>(
  FollowingFeedNotifier.new,
);
