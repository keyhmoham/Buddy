import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/utils/merge_feeds.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/found_at.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/post.dart';
import '../../messengers/data/place_reads.dart';
import '../../messengers/presentation/found/network_post.dart';
import '../../messengers/presentation/found/place_actions.dart';
import '../../posts/domain/feed_post_mapper.dart';
import '../../posts/presentation/feed_post_card.dart';
import 'following_feed.dart';

/// A post of those the person follows, wherever they follow them.
sealed class FollowedPost {
  const FollowedPost();
  DateTime get at;
}

/// One written in Decillion.
class PostHere extends FollowedPost {
  const PostHere(this.post);
  final SocialPost post;

  @override
  DateTime get at => post.createdAt;
}

/// One of a network the person has an account on.
class PostThere extends FollowedPost {
  const PostThere(this.found);
  final FoundAt found;

  @override
  DateTime get at => DateTime.fromMillisecondsSinceEpoch(found.hit.message?.ts ?? 0);
}

/// Everything read so far of those the person follows, in one list.
@immutable
class FollowedPosts {
  const FollowedPosts._(this.posts, {required this.waiting, required this.here, required this.there});

  /// Decillion's posts and those of the networks, newest first; a network that ranks its posts keeps its order. [only]
  /// leaves one source: [decillion], or a network.
  factory FollowedPosts.of(FollowingFeed feed, PlaceState networks, {String only = ''}) {
    final here = only.isEmpty || only == decillion;
    final lists = [
      for (final l in networks.lists)
        if (only.isEmpty || only == l.source.platform) l,
    ];
    final records = here ? feed.records : const <SocialPost>[];
    final all = mergeFeeds<FollowedPost>([
      // Until its first page is there Decillion holds nobody up, nor after it failed.
      (items: [for (final p in records) PostHere(p)], more: records.isNotEmpty && feed.hasMore),
      for (final l in lists) (items: [for (final f in l.part.items) PostThere(f)], more: l.part.more),
    ], when: (p) => p.at);
    return FollowedPosts._(
      all.items,
      waiting:
          all.items.isEmpty && (here && feed.loading || lists.any((l) => l.loading || !l.asked && l.error.isEmpty)),
      here: all.wanted.contains(0),
      there: {
        for (final (i, l) in lists.indexed)
          if (all.wanted.contains(i + 1)) l.source.key,
      },
    );
  }

  static const decillion = 'decillion';
  final List<FollowedPost> posts;

  /// Nothing to show yet, and an answer is on its way.
  final bool waiting;

  /// Which sources have to be read on before the list can: Decillion, and accounts of networks.
  final bool here;
  final Set<String> there;

  /// Reads on where the list ended.
  void more(WidgetRef ref) {
    if (here) unawaited(ref.read(followingFeedProvider.notifier).loadMore());
    if (there.isNotEmpty) unawaited(ref.read(placeProvider(Places.feed).notifier).more(there));
  }
}

/// The card of a post of those the person follows.
class FollowedPostCard extends ConsumerWidget {
  const FollowedPostCard(this.post, {super.key});
  final FollowedPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (post) {
      case PostHere(:final post):
        final feed = ref.read(followingFeedProvider.notifier);
        final space = ref.watch(followingFeedProvider.select((f) => f.spaceNames[post.spaceId]));
        return FeedPostCard(
          key: ValueKey('feed-post-${post.id}'),
          post: feedPostFromServer(post, workspace: space),
          onToggleLike: () => feed.toggleLike(post.id, post.likedByMe),
          onEdited: (body) => feed.edited(post.id, body),
          onDeleted: () => feed.deleted(post.id),
          onShared: feed.load,
        );
      case PostThere(:final found):
        final actions = ref.watch(placeActionsProvider);
        return actions == null
            ? const SizedBox.shrink()
            : NetworkPost(
                key: ValueKey('feed-post-${found.source.key}-${found.hit.id}'),
                found: found,
                actions: actions,
              );
    }
  }
}

/// The newest of [FollowedPosts], for a page that has more to show than them.
class FollowedPreview extends ConsumerStatefulWidget {
  const FollowedPreview({super.key, required this.onMore, this.shown = true});

  /// Opens all of them.
  final VoidCallback onMore;

  /// Whether the page is on screen: the networks are asked only then.
  final bool shown;

  @override
  ConsumerState<FollowedPreview> createState() => _FollowedPreviewState();
}

class _FollowedPreviewState extends ConsumerState<FollowedPreview> {
  static const _few = 4;

  /// A look older than this is taken again when the page comes back.
  static const _old = Duration(minutes: 10);

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(FollowedPreview old) {
    super.didUpdateWidget(old);
    if (widget.shown && !old.shown) _ask();
  }

  void _ask() {
    if (!widget.shown) return;
    // Not while building: the answer changes what this page watches.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final reader = ref.read(placeProvider(Places.feed).notifier);
      await reader.ask();
      if (mounted) await reader.freshen(_old);
    });
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => inlineText(context, en, fa);
    final all = FollowedPosts.of(ref.watch(followingFeedProvider), ref.watch(placeProvider(Places.feed)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(t('From those you follow', 'از دنبال‌شده‌ها'), more: t('More', 'بیشتر'), onMore: widget.onMore),
        if (all.waiting && widget.shown)
          const SkeletonPost()
        else if (all.posts.isEmpty)
          ListCard(
            children: [
              AppRow(
                leading: const IconTile(AppIcons.feed),
                title: t('Nothing new yet', 'هنوز چیز تازه‌ای نیست'),
                subtitle: Text(
                  t(
                    'Posts of the people and spaces you follow show here.',
                    'پست‌های کسانی که دنبال می‌کنید اینجا می‌آید.',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
                end: const RowArrow(),
                onTap: widget.onMore,
              ),
            ],
          )
        else ...[
          for (final p in all.posts.take(_few)) FollowedPostCard(p),
          SizedBox(height: context.space(4)),
          ListCard(
            children: [
              AppRow(
                key: const ValueKey('followed-all'),
                leading: const IconTile(AppIcons.feed),
                title: t('All posts', 'همه‌ی پست‌ها'),
                end: const RowArrow(),
                onTap: widget.onMore,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
