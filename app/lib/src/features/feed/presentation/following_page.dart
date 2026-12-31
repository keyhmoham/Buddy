import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/brand.dart';
import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/near_end.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../shared/rich_text/post_editor.dart';
import '../../messengers/data/place_reads.dart';
import '../../messengers/presentation/network_mark.dart';
import 'followed_posts.dart';
import 'following_feed.dart';

/// Everything those the person follows posted, in Decillion and on their networks, and the way to post in Decillion.
class FollowingPage extends ConsumerStatefulWidget {
  const FollowingPage({super.key, this.tab = '', this.onTab});

  /// Whose posts are shown: Decillion's, one network's, or everyone's for any
  /// other word.
  final String tab;

  /// The person went to the posts of another.
  final ValueChanged<String>? onTab;

  @override
  ConsumerState<FollowingPage> createState() => _FollowingPageState();
}

class _FollowingPageState extends ConsumerState<FollowingPage> {
  static final _networks = placeProvider(Places.feed);

  FollowingFeedNotifier get _feed => ref.read(followingFeedProvider.notifier);

  late String _only = widget.tab;

  @override
  void didUpdateWidget(FollowingPage old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _only = widget.tab;
  }

  void _pick(String source) {
    setState(() => _only = source);
    widget.onTab?.call(source);
  }

  @override
  void initState() {
    super.initState();
    // A fresh look at the feed, once the page is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_feed.load());
      unawaited(ref.read(_networks.notifier).ask());
    });
  }

  Future<void> _post() async {
    final body = await showPostEditor(context, hint: context.l10n.shareYourAnalysis);
    if (body == null || body.trim().isEmpty) return;
    final id = await _feed.publish(body.trim());
    if (!mounted) return;
    context.showMessage(id != null ? context.l10n.postPublished : context.l10n.failedToPublish);
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(followingFeedProvider);
    final networks = ref.watch(_networks);
    // One tab for each network that has a feed, whatever the number of its accounts.
    final sources = [
      '',
      FollowedPosts.decillion,
      ...{for (final l in networks.lists) l.source.platform},
    ];
    final only = sources.contains(_only) ? _only : '';
    final all = FollowedPosts.of(feed, networks, only: only);
    final failed = [
      for (final l in networks.failed)
        if (only.isEmpty || only == l.source.platform) l,
    ];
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
      body: LayoutBuilder(
        builder: (context, box) {
          // The room there is: on a wide window this page is a panel beside the chat.
          final pad = AppLayout.columnMargin(context, box.maxWidth);
          return ScrollEdges(
            inset: EdgeInsets.fromLTRB(pad, context.space(4), pad, 0),
            top: sources.length > 2
                ? SegmentedTabBar(
                    key: const ValueKey('followed-sources'),
                    labels: [
                      for (final s in sources)
                        switch (s) {
                          '' => inlineText(context, 'All', 'همه'),
                          FollowedPosts.decillion => Brand.shown,
                          _ => networkName(s),
                        },
                    ],
                    selectedIndex: sources.indexOf(only),
                    onTap: (i) => _pick(sources[i]),
                  )
                : null,
            child: _posts(context, all, failed, pad),
          );
        },
      ),
    );
  }

  Future<void> _refresh() => Future.wait([_feed.load(), ref.read(_networks.notifier).refresh()]);

  Widget _posts(BuildContext context, FollowedPosts all, List<PlaceList> failed, double pad) {
    final posts = all.posts;
    final around = EdgeInsets.fromLTRB(pad, context.space(8), pad, context.space(32));
    if (posts.isEmpty && failed.isEmpty) {
      return all.waiting
          ? ListView(padding: around, children: const [SkeletonPost(), SkeletonPost()])
          : _EmptyFeed(message: context.l10n.nothingHereYetFollowPeopleOr, hint: '', icon: AppIcons.feed);
    }
    final goesOn = all.here || all.there.isNotEmpty;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: NearEnd(
        onNear: () => all.more(ref),
        within: 900,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: around,
          itemCount: failed.length + posts.length + (goesOn ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < failed.length) return _Failed(failed[index], onRetry: ref.read(_networks.notifier).retry);
            final i = index - failed.length;
            return i < posts.length ? FollowedPostCard(posts[i]) : const SkeletonPost();
          },
        ),
      ),
    );
  }
}

/// An account whose posts could not be read; the others are there.
class _Failed extends StatelessWidget {
  const _Failed(this.list, {required this.onRetry});
  final PlaceList list;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 8)),
    child: ListCard(
      children: [
        AppRow(
          leading: const IconTile(AppIcons.cloudOff, warning: true),
          title: inlineText(
            context,
            'The posts of ${list.source.name} did not load',
            'پست‌های ${list.source.name} بارگذاری نشد',
          ),
          titleLines: 2,
          subtitle: Text(errorText(list.error), style: AppRow.subtitleStyle(context)),
          end: TextButton(onPressed: () => unawaited(onRetry()), child: Text(context.l10n.tryAgain)),
        ),
      ],
    ),
  );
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
            child: Icon(icon, size: context.iconSize(34), color: scheme.onSurfaceVariant),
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
