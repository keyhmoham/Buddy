import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/feed_post.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../../design/theme/shapes.dart';

/// A post in small, as the share and comments panels show it: its author and the start of its text.
class SharePostPreview extends StatelessWidget {
  const SharePostPreview({super.key, required this.post});
  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = post.isForward ? post.forwardName : post.name;
    final text = markupPreview(post.body);
    return Container(
      padding: context.insets(const EdgeInsets.all(12)),
      decoration: context.surfaceDecoration(SurfaceRole.card, radius: AppShape.inner),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppAvatar(
            post.initials,
            color: ThemeRoles.identity(context, post.authorId),
            radius: 18,
            avatar: post.isForward ? post.forwardAvatar : post.avatar,
            identity: post.isForward ? post.forwardAuthorId : post.authorId,
          ),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      letterSpacing: -.2, fontWeight: context.weight(700)),
                ),
                SizedBox(height: context.space(2)),
                Text(
                  text.isEmpty ? context.l10n.aPost2 : text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.label,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class QuickAction extends StatelessWidget {
  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: context.style.shape(AppShape.controlOf(context), side: context.surfaceEdge(SurfaceRole.card)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 12, horizontal: 10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: context.iconSize(19), color: scheme.primary),
              SizedBox(width: context.space(8)),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: context.weight(700),
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ShareSectionLabel extends StatelessWidget {
  const ShareSectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: SectionTitle.styleOf(context));
}

/// A feed to repost to: its picture with a check when picked, and its name.
class FeedTarget extends StatelessWidget {
  const FeedTarget({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(context.corners(16)),
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              SizedBox(height: context.space(4)),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: context.motion(160),
                    padding: context.insets(const EdgeInsets.all(2)),
                    decoration: ShapeDecoration(
                      shape: context.style.shapeOf(context.corners(20), side: BorderSide(
                        width: 2,
                        color: selected ? scheme.primary : Colors.transparent,
                      )),
                    ),
                    child: child,
                  ),
                  if (selected)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: scheme.primary,
                        child: Icon(
                          AppIcons.check,
                          size: context.iconSize(14),
                          color: scheme.onPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: context.space(6)),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.small,
                  fontWeight: selected ? context.weight(700) : context.weight(500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chat or room to send the post to, with a round check box.
class ChatTarget extends StatelessWidget {
  const ChatTarget({
    required this.chat,
    required this.selected,
    required this.onTap,
    this.userId = '',
  });
  final ChatSummary chat;
  final bool selected;
  final VoidCallback onTap;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = chat.saved
        ? context.l10n.yourAssistant
        : chat.direct
        ? (chat.peer?.isAgent ?? false)
              ? context.l10n.agent
              : (chat.peer?.handle.isNotEmpty ?? false)
              ? '@${chat.peer!.handle}'
              : context.l10n.directChat
        : context.l10n.room(chat.spaceName);
    return Material(
      color: selected
          ? ThemeRoles.selectedFill(context)
          : Colors.transparent,
      shape: context.style.shapeOf(context.corners(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 7)),
          child: Row(
            children: [
              ChatAvatar(chat: chat, radius: 20),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    Text(
                      subtitle,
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
              AnimatedContainer(
                duration: context.motion(160),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? scheme.primary : Colors.transparent,
                  border: Border.all(
                    width: 2,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                ),
                child: selected
                    ? Icon(
                        AppIcons.check,
                        size: context.iconSize(16),
                        color: scheme.onPrimary,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Note extends StatelessWidget {
  const Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 20)),
      child: Row(
        children: [
          Icon(icon, size: context.iconSize(18), color: scheme.onSurfaceVariant),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
