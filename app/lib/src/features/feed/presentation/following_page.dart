import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../posts/presentation/feed_post_card.dart';
import 'following_feed.dart';
import '../../../design/theme/shapes.dart';
import '../../../shared/rich_text/post_editor.dart';

/// The Following feed as its own page: posts, load-more, and Post.
class FollowingPage extends ConsumerStatefulWidget {
  const FollowingPage({super.key});

  @override
  ConsumerState<FollowingPage> createState() => _FollowingPageState();
}

class _FollowingPageState extends ConsumerState<FollowingPage> {
  FollowingFeedNotifier get _feed => ref.read(followingFeedProvider.notifier);

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 300) {
        unawaited(_feed.loadMore());
      }
    });
    // A fresh look at the feed, once the page is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_feed.load());
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final body = await showPostEditor(context, hint: context.l10n.shareYourAnalysis);
    if (body == null || body.trim().isEmpty) return;
    final id = await _feed.publish(body.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(id != null ? context.l10n.postPublished : context.l10n.failedToPublish)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(followingFeedProvider);
    final pad = AppLayout.columnMargin(
      context,
      MediaQuery.sizeOf(context).width,
    );
    return Scaffold(
      appBar: PageAppBar(
        title: Text(appL10n.data('Following')),
        actions: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 8)),
            child: IconButton(
              tooltip: context.l10n.newPost,
              onPressed: () => unawaited(_post()),
              icon: const Icon(AppIcons.pencil),
            ),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          final posts = feed.posts;
          if (posts.isEmpty) {
            return _EmptyFeed(
              message: context.l10n.nothingHereYetFollowPeopleOr,
              hint: '',
              icon: AppIcons.feed,
            );
          }
          return ListView.builder(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(pad, context.space(8), pad, context.space(32)),
            itemCount: posts.length + (feed.loadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= posts.length) return const SkeletonPost();
              final post = posts[index];
              final id = post.serverId ?? '';
              return FeedPostCard(
                key: ValueKey('feed-post-$id'),
                post: post,
                onToggleLike: () => _feed.toggleLike(id, post.liked),
                onEdited: (body) => _feed.edited(id, body),
                onDeleted: () => _feed.deleted(id),
                onShared: _feed.load,
              );
            },
          );
        },
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({this.message, this.hint, this.icon = AppIcons.searchX});
  final String? message;

  /// The line under the message; null is the search results' "try a different search or tab", empty says nothing.
  final String? hint;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: ShapeDecoration(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: context.style.shapeOf(context.corners(AppShape.inner)),
            ),
            child: Icon(
              icon,
              size: context.iconSize(34),
              color: scheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: context.space(14)),
          Text(
            message ?? context.l10n.noMatchingResults,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
          ),
          if (hint != '') ...[
            SizedBox(height: context.space(4)),
            Text(
              hint ?? context.l10n.tryADifferentSearchOrTab,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
