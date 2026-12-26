import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/feed_post.dart';
import '../../../shared/app_dependencies.dart';
import '../../posts/presentation/feed_post_card.dart';
import 'search_feed_view_model.dart';

/// The Following feed as its own page: posts, load-more, and Post.
class FollowingPage extends StatefulWidget {
  const FollowingPage({
    required this.model,
    required this.dependencies,
    required this.onPost,
    required this.onLike,
  });

  final SearchFeedViewModel model;
  final AppDependencies dependencies;
  final Future<void> Function() onPost;
  final void Function(FeedPost post) onLike;

  @override
  State<FollowingPage> createState() => _FollowingPageState();
}

class _FollowingPageState extends State<FollowingPage> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 300) {
        unawaited(widget.model.loadMore());
      }
    });
    // A fresh look at the feed, once the page is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.model.load());
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              onPressed: () => unawaited(widget.onPost()),
              icon: const Icon(AppIcons.pencil),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.model,
        builder: (context, _) {
          final posts = widget.model.followingPosts;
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
            itemCount: posts.length + (widget.model.loadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= posts.length) return const SkeletonPost();
              final post = posts[index];
              final id = post.serverId ?? '';
              return FeedPostCard(
                key: ValueKey('feed-post-$id'),
                post: post,
                dependencies: widget.dependencies,
                onToggleLike: () => widget.onLike(post),
                onEdited: (body) => widget.model.edited(id, body),
                onDeleted: () => widget.model.deleted(id),
                onShared: widget.model.load,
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
              shape: RoundedRectangleBorder(
                borderRadius: AppShape.borderRadius(context, AppShape.inner),
              ),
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
