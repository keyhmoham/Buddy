import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/paged.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/near_end.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/post.dart';
import '../../../shared/rich_text/post_editor.dart';
import '../../posts/domain/feed_post_mapper.dart';
import '../../posts/presentation/feed_post_card.dart';
import '../data/space_feed.dart';
import 'workspace_wallpaper.dart';

/// What is posted in the space [spaceId], as a page of its own.
class SpaceFeedPage extends ConsumerWidget {
  const SpaceFeedPage({super.key, required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spaces = ref.watch(mySpacesProvider).value;
    return SocialFeed(
      workspace: spaces?.where((s) => s.id == spaceId).firstOrNull?.name ?? '',
      spaceId: spaceId,
      flat: true,
    );
  }
}

class SocialFeed extends ConsumerStatefulWidget {
  const SocialFeed({
    super.key,
    required this.workspace,
    this.spaceId = '',
    this.flat = false,
    this.topContentInset = 0,
  });
  final String workspace;
  final String spaceId;
  final bool flat;
  final double topContentInset;
  @override
  ConsumerState<SocialFeed> createState() => _SocialFeedState();
}

class _SocialFeedState extends ConsumerState<SocialFeed> {
  bool _publishing = false;

  AsyncNotifierProvider<SpaceFeed, Paged<SocialPost>> get _posts => spaceFeedProvider(widget.spaceId);

  Future<void> _publish(String text) async {
    if (_publishing || widget.spaceId.isEmpty) return;
    setState(() => _publishing = true);
    try {
      await ref.read(_posts.notifier).publish(text.trim());
      if (mounted) context.showMessage(context.l10n.postedToThisWorkspace);
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.postFailed(errorText(e)));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _openComposer() async {
    final md = await showPostEditor(context, hint: context.l10n.writeTo(widget.workspace));
    if (md == null || md.trim().isEmpty) return;
    await _publish(md);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    // Without the space's id there is nothing to ask for: the node would
    // answer with the posts of everyone the person follows.
    final feed = widget.spaceId.isEmpty ? const AsyncLoading<Paged<SocialPost>>() : ref.watch(_posts);
    final posts = feed.value?.items ?? const <SocialPost>[];
    final header = Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(18, 18, 18, 10)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workspace == 'Home' ? context.l10n.universalFeed : '$workspace feed',
                  style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                ),
                Text(
                  workspace == 'Home' ? context.l10n.publicPlatformPosts : context.l10n.postsFromThisWorkspace,
                  style: TextStyle(fontSize: context.text.small),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final postWidgets = [if (widget.spaceId.isNotEmpty) _composer(context)];
    if (feed.isLoading && !feed.hasValue) {
      postWidgets.add(const SkeletonList(itemCount: 3, item: SkeletonPost()));
    } else if (posts.isEmpty) {
      postWidgets.add(
        Padding(
          padding: context.insets(const EdgeInsets.all(28)),
          child: Center(
            child: Text(
              context.l10n.noPostsInThisWorkspaceYet,
              style: TextStyle(fontSize: context.text.small, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    } else {
      postWidgets.addAll(
        posts.map(
          (p) => FeedPostCard(
            key: ValueKey('space-post-${p.id}'),
            post: feedPostFromServer(p),
            onToggleLike: () => ref.read(_posts.notifier).toggleLike(p),
            onEdited: (body) =>
                ref.read(_posts.notifier).change(p.id, (old) => old.copyWith(body: body, editedAt: DateTime.now())),
            onDeleted: () => ref.read(_posts.notifier).remove(p.id),
            onShared: () => ref.invalidate(_posts),
          ),
        ),
      );
    }
    if (feed.value?.loadingMore ?? false) {
      postWidgets.add(const SkeletonPost());
    }
    final body = NearEnd(
      onNear: () {
        if (widget.spaceId.isNotEmpty) unawaited(ref.read(_posts.notifier).more());
      },
      child: widget.flat
          ? ListView(
              padding: EdgeInsets.fromLTRB(
                context.space(12),
                widget.topContentInset,
                context.space(12),
                context.space(24),
              ),
              // In the app's own design the bar above already names the space.
              children: [
                SizedBox(height: context.space(8)),
                ...postWidgets,
              ],
            )
          : ListView(padding: context.insets(const EdgeInsets.symmetric(horizontal: 12)), children: postWidgets),
    );
    if (widget.flat) return WorkspacePanel(flat: true, child: body);
    return WorkspacePanel(
      flat: widget.flat,
      child: ScrollEdges(top: header, child: body),
    );
  }

  Widget _composer(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 10)),
      child: ListCard(
        children: [
          AppRow(
            onTap: _publishing ? null : _openComposer,
            title: _publishing ? context.l10n.publishing : context.l10n.writeAPostForThisWorkspace,
            minHeight: 56,
            leading: Icon(AppIcons.notebookPen, size: context.iconSize(22), color: p.onSoft),
            end: _publishing
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(AppIcons.plus, size: context.iconSize(22), color: p.icon),
          ),
        ],
      ),
    );
  }
}
