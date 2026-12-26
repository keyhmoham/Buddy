import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/halo_avatar.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/files/file_types.dart';
import '../../../shared/rich_text/rich_post_content.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../conversation/presentation/widgets/attachment_bubble.dart';
import '../../posts/domain/feed_post_mapper.dart';
import '../../posts/presentation/feed_post_card.dart';
import 'workspace_explore.dart';
import 'workspace_format.dart';
import 'workspace_profile.dart';

/// A post found by search, in full as the feed shows it; liking it here
/// likes it.
class SearchPostCard extends StatefulWidget {
  const SearchPostCard({
    super.key,
    required this.post,
    required this.dependencies,
  });
  final SocialPost post;
  final AppDependencies dependencies;

  @override
  State<SearchPostCard> createState() => _SearchPostCardState();
}

class _SearchPostCardState extends State<SearchPostCard> {
  late SocialPost _post = widget.post;
  bool _deleted = false;

  Future<void> _toggleLike() async {
    final was = _post;
    final liked = !was.likedByMe;
    setState(
      () => _post = was.withLike(
        likes: liked ? was.likes + 1 : (was.likes > 0 ? was.likes - 1 : 0),
        likedByMe: liked,
      ),
    );
    try {
      if (liked) {
        await widget.dependencies.service.likePost(was.id);
      } else {
        await widget.dependencies.service.unlikePost(was.id);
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
          dependencies: widget.dependencies,
          onToggleLike: _toggleLike,
          onEdited: (body) => setState(
            () => _post = _post.copyWith(body: body, editedAt: DateTime.now()),
          ),
          onDeleted: () => setState(() => _deleted = true),
        );
}

/// A file found by search, on a card made for its kind: a video under a
/// play button, audio with its waveform, a picture or GIF, a link or a
/// document; with its name and when it was shared.
class SearchMediaCard extends StatelessWidget {
  const SearchMediaCard({required this.file, required this.service});
  final UploadedFile file;
  final BuddyService service;

  @override
  Widget build(BuildContext context) {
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
    final when = file.createdAt == null ? '' : timeAgo(file.createdAt!);
    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)- 2),
      ),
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
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontWeight: context.weight(700),
                      ),
                    ),
                  ),
                  Text(
                    [
                      kind,
                      file.humanSize,
                      if (when.isNotEmpty) when,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: context.text.small,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.space(10)),
              AttachmentBubble(
                file: file,
                headers: service.authHeaders(),
                resolveUrl: (f) => service.fileContentUrl(f.id),
                fetchBytes: (f) => service.downloadFile(f.id),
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
    required this.section,
    required this.title,
    this.subtitle,
    this.feed = false,
    required this.index,
    this.onOpen,
    this.spaceId = '',
    this.avatar = '',
    this.dependencies,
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
  final AppDependencies? dependencies;

  VoidCallback? _open(BuildContext context) => feed
      ? onOpen
      : _hasProfile
      ? () => openEntityProfile(context, section, title, dependencies, spaceId)
      : null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = ThemeRoles.identity(context, '$section::$title');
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
                      radius: 18,
                    )
                  : Builder(builder: (context) {
                      const radius = 18.0;
                      final size = radius * 2;
                      final corners = context.avatarBorderRadius(size);
                      final picture = Avatars.of(avatar);
                      return HaloRing(
                        accent: color,
                        borderRadius: corners,
                        child: AvatarFace(
                          size: size,
                          borderRadius: corners,
                          backgroundColor: color.withValues(alpha: .18),
                          foregroundImage: picture,
                          onImageError:
                              picture == null ? null : (_, __) {},
                          child: Icon(
                            sectionIcon(section),
                            color: color,
                            size: context.iconSize(18),
                          ),
                        ),
                      );
                    }),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.body,
                        fontWeight: context.weight(700),
                      ),
                    ),
                    SizedBox(height: context.space(2)),
                    Text(
                      subtitle ?? _description(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (open != null)
                Icon(
                  AppIcons.chevronForward,
                  size: context.iconSize(20),
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _description() => switch (section) {
    'Users' => appL10n.personOnBuddy,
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
  bool get _hasProfile => const [
    'Users',
    'Agents',
    'Apps',
    'Workspaces',
    'Spaces',
    'Rooms',
  ].contains(section);
}

/// A post found by the feed's search, rendered in full.
class PostPreview extends StatelessWidget {
  const PostPreview({required this.post, this.dependencies});
  final SocialPost post;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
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
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: context.insets(const EdgeInsets.fromLTRB(22, 4, 22, 22)),
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: context.text.body, height: 1.45),
              child: RichPostContent(
                post.body,
                headers: dependencies?.service.authHeaders() ?? const {},
                resolveUrl: dependencies?.service.resolveContentUrl,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
