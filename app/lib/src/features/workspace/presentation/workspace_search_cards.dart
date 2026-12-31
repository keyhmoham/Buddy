import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/files/file_types.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/rich_text/rich_post_content.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../conversation/presentation/widgets/attachment_bubble.dart';
import '../../posts/domain/feed_post_mapper.dart';
import '../../posts/presentation/feed_post_card.dart';
import '../data/one_post.dart';

/// A post found by search, in full as the feed shows it; liking it here
/// likes it.
class SearchPostCard extends ConsumerStatefulWidget {
  const SearchPostCard({super.key, required this.post});
  final SocialPost post;

  @override
  ConsumerState<SearchPostCard> createState() => _SearchPostCardState();
}

class _SearchPostCardState extends ConsumerState<SearchPostCard> {
  late SocialPost _post = widget.post;
  bool _deleted = false;

  Future<void> _toggleLike() async {
    final was = _post;
    final liked = !was.likedByMe;
    setState(
      () => _post = was.withLike(likes: liked ? was.likes + 1 : (was.likes > 0 ? was.likes - 1 : 0), likedByMe: liked),
    );
    try {
      if (liked) {
        await ref.read(tootiServiceProvider).likePost(was.id);
      } else {
        await ref.read(tootiServiceProvider).unlikePost(was.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _post = was);
    }
  }

  @override
  Widget build(BuildContext context) => _deleted
      ? const SizedBox.shrink()
      : FeedPostCard(
          post: feedPostFromServer(_post),
          onToggleLike: _toggleLike,
          onEdited: (body) => setState(() => _post = _post.copyWith(body: body, editedAt: DateTime.now())),
          onDeleted: () => setState(() => _deleted = true),
        );
}

/// A file found by search, on a card made for its kind: a video under a
/// play button, audio with its waveform, a picture or GIF, a link or a
/// document; with its name and when it was shared.
class SearchMediaCard extends ConsumerWidget {
  const SearchMediaCard({super.key, required this.file});
  final UploadedFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final type = FileType.of(file.name);
    final kind = file.isGif
        ? 'GIF'
        : file.isImage
        ? context.l10n.image
        : file.isVideo
        ? context.l10n.video
        : file.isPlayableAudio
        ? context.l10n.audio2
        : type.kind.name[0].toUpperCase() + type.kind.name.substring(1);
    final when = agoOf(context, file.createdAt);
    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: context.style.shape(AppShape.innerOf(context) - 2),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 14, 14)),
        child: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    file.isVideo
                        ? AppIcons.clapperboard
                        : file.isPlayableAudio
                        ? AppIcons.audioLines
                        : file.isGif
                        ? AppIcons.clapperboard
                        : file.isImage
                        ? AppIcons.image
                        : type.icon,
                    size: context.iconSize(16),
                    color: type.color,
                  ),
                  SizedBox(width: context.space(6)),
                  Expanded(
                    child: Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                    ),
                  ),
                  Text(
                    [kind, file.humanSize, if (when.isNotEmpty) when].join(' · '),
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              SizedBox(height: context.space(10)),
              AttachmentBubble(
                file: file,
                headers: ref.watch(tootiServiceProvider).authHeaders(),
                resolveUrl: (f) => ref.read(tootiServiceProvider).fileContentUrl(f.id),
                fetchBytes: (f) => ref.read(tootiServiceProvider).downloadFile(f.id),
                maxWidth: math.min(box.maxWidth, 520),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One search result as a compact row: its icon, name and a line about it.
class SearchResultCard extends StatelessWidget {
  const SearchResultCard({
    super.key,
    required this.section,
    required this.title,
    this.subtitle,
    this.feed = false,
    required this.index,
    this.onOpen,
    this.spaceId = '',
    this.avatar = '',
  });
  final String section, title;

  /// The picture of what was found, shown over its icon ("" if none).
  final String avatar;

  /// What the result says about itself (the generic blurb otherwise).
  final String? subtitle;

  /// A feed search result: [onOpen] opens it.
  final bool feed;
  final VoidCallback? onOpen;
  final int index;
  final String spaceId;

  VoidCallback? _open(BuildContext context) => feed
      ? onOpen
      : _hasProfile
      ? () => AppRoutes.current.open(
          context,
          AppPaths.profile(section: section, title: title, space: spaceId),
          known: title,
        )
      : null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final open = _open(context);
    return Material(
      color: Colors.transparent,
      shape: context.style.shape(context.corner(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
          child: Row(
            children: [
              section == 'Agents' || section == 'Apps'
                  ? BotAvatar.fromFields(
                      id: title,
                      name: title,
                      kind: section == 'Apps' ? 'tool' : 'agent',
                      avatar: avatar,
                      size: 36,
                    )
                  : AppAvatar(title, size: 36, avatar: avatar, icon: section == 'Users' ? null : sectionIcon(section)),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
                    ),
                    SizedBox(height: context.space(2)),
                    Text(
                      subtitle ?? _description(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (open != null)
                Icon(AppIcons.chevronForward, size: context.iconSize(20), color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  String _description() => switch (section) {
    'Users' => appL10n.personOnTooti,
    'Agents' => appL10n.agent,
    'Apps' => appL10n.app,
    'Rooms' => appL10n.room2,
    'Workspaces' || 'Spaces' => appL10n.space,
    'Documents' => appL10n.document,
    'Messages' => appL10n.message2,
    'Links' => appL10n.link2,
    'Media' => appL10n.media,
    'GIFs' => 'GIF',
    'Posts' => appL10n.post,
    _ => appL10n.result,
  };
  bool get _hasProfile => const ['Users', 'Agents', 'Apps', 'Workspaces', 'Spaces', 'Rooms'].contains(section);
}

/// A post found by the feed's search, rendered in full.
/// The page of the post [id]. What is [known] of it shows at once.
class PostPage extends ConsumerStatefulWidget {
  const PostPage({super.key, required this.id, this.known});
  final String id;
  final SocialPost? known;

  @override
  ConsumerState<PostPage> createState() => _PostPageState();
}

class _PostPageState extends ConsumerState<PostPage> {
  // It outlives what the one who opened the page handed over.
  late final _known = widget.known;

  @override
  Widget build(BuildContext context) {
    if (_known case final post?) return PostPreview(post: post);
    final read = ref.watch(postProvider(widget.id));
    return switch (read) {
      AsyncData(:final value) => PostPreview(post: value),
      AsyncError(:final error) => Padding(
        padding: context.insets(const EdgeInsets.all(22)),
        child: SettingsError(errorText(error), onRetry: () => ref.invalidate(postProvider(widget.id))),
      ),
      _ => Padding(padding: context.insets(const EdgeInsets.all(22)), child: const SkeletonList(itemCount: 1)),
    };
  }
}

class PostPreview extends ConsumerWidget {
  const PostPreview({super.key, required this.post});
  final SocialPost post;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // In a bottom sheet the title scrolls away with the post.
    final scrolls = AppSheetScope.inBottomSheetOf(context);
    final title = Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(22, 14, 8, 4)),
      child: Row(
        children: [
          Icon(AppIcons.newspaper, color: scheme.primary),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Text(
              context.l10n.post,
              style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
            ),
          ),
          IconButton(
            tooltip: context.l10n.close,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );
    final body = Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(22, 4, 22, 22)),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: context.text.body, height: 1.45),
        child: RichPostContent(
          post.body,
          headers: ref.watch(tootiServiceProvider).authHeaders(),
          resolveUrl: ref.watch(tootiServiceProvider).resolveContentUrl,
        ),
      ),
    );
    return ScrollEdges(
      hug: true,
      top: scrolls ? null : title,
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (scrolls) title, body]),
      ),
    );
  }
}

IconData sectionIcon(String section) => switch (section) {
  'Users' => AppIcons.people,
  'Agents' => AppIcons.bot,
  'Apps' => AppIcons.puzzle,
  'Media' => AppIcons.images,
  'Documents' => AppIcons.fileText,
  'Links' => AppIcons.link,
  'GIFs' => AppIcons.clapperboard,
  'Messages' => AppIcons.chat,
  'Posts' => AppIcons.feed,
  'Rooms' => AppIcons.messagesSquare,
  'Workspaces' || 'Spaces' => AppIcons.hub,
  'Chats' => AppIcons.messagesSquare,
  _ => AppIcons.search,
};
