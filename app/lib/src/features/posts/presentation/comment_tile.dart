import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../domain/models/post.dart';
import '../../../shared/rich_text/rich_post_content.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../design/theme/shapes.dart';

/// The name a comment's author goes by: their display name, else their
/// @handle — never their account id.
String commentAuthorName(SocialPost c) => c.authorName.isNotEmpty
    ? c.authorName
    : c.authorHandle.isNotEmpty
    ? '@${c.authorHandle}'
    : appL10n.member;

/// Up to two initials of [name] ("Ada Lovelace" → "AL", "@ada" → "A").
String initialsOf(String name) {
  final words = name
      .replaceAll(RegExp(r'[@_.\-]+'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

String _timeAgo(DateTime t) =>
    appDigits(_timeAgoText(t));

String _timeAgoText(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return '${d.inDays ~/ 7}w';
}

/// One comment: its author's picture, a soft bubble with their name, the
/// time and the text, and a row of actions beneath it.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.mine,
    required this.byPostAuthor,
    required this.busy,
    required this.headers,
    this.resolveUrl,
    required this.onLike,
    required this.onReply,
    required this.onCopy,
    required this.onDelete,
    required this.onReport,
  });
  final SocialPost comment;
  final bool mine;
  final bool byPostAuthor;
  final bool busy;
  final Map<String, String> headers;
  final String Function(String url)? resolveUrl;
  final VoidCallback onLike;
  final VoidCallback onReply;
  final VoidCallback onCopy;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = commentAuthorName(comment);
    void openAuthor() =>
        PostLinks.open(context, comment.authorId, comment.authorHandle);
    final muted = TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant);
    return AnimatedOpacity(
      duration: context.motion(160),
      opacity: busy ? .55 : 1,
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 2)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: openAuthor,
              customBorder: const CircleBorder(),
              child: AppAvatar(
                initialsOf(name),
                color: ThemeRoles.identity(context, comment.authorId),
                radius: 17,
                avatar: comment.authorAvatar,
                identity: comment.authorId,
              ),
            ),
            SizedBox(width: context.space(10)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onLongPress: onCopy,
                    child: Container(
                      width: double.infinity,
                      padding: context.insets(const EdgeInsets.fromLTRB(14, 9, 14, 11)),
                      decoration: ShapeDecoration(
                        color: context.surfaceColor(SurfaceRole.inset),
                        shape: context.style.shapeOf(BorderRadiusDirectional.only(
                          topStart: Radius.circular(context.corner(6)),
                          topEnd: Radius.circular(context.corner(20)),
                          bottomStart: Radius.circular(context.corner(20)),
                          bottomEnd: Radius.circular(context.corner(20)),
                        ).resolve(Directionality.of(context))),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: InkWell(
                                  onTap: openAuthor,
                                  customBorder: context.style.shapeOf(context.corners(6)),
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: context.text.body,
                                      fontWeight: context.weight(700),
                                    ),
                                  ),
                                ),
                              ),
                              if (byPostAuthor) ...[
                                SizedBox(width: context.space(6)),
                                _Badge(context.l10n.author, scheme.primary),
                              ] else if (mine) ...[
                                SizedBox(width: context.space(6)),
                                _Badge(context.l10n.you, scheme.tertiary),
                              ],
                              SizedBox(width: context.space(6)),
                              Text(
                                '· ${_timeAgo(comment.createdAt)}',
                                style: muted,
                              ),
                            ],
                          ),
                          SizedBox(height: context.space(3)),
                          DefaultTextStyle.merge(
                            style: TextStyle(fontSize: context.text.body, height: 1.4),
                            child: RichPostContent(
                              comment.body,
                              headers: headers,
                              resolveUrl: resolveUrl,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      _TextAction(
                        icon: comment.likedByMe
                            ? AppIcons.heartFilled
                            : AppIcons.heart,
                        label: comment.likes > 0 ? '${comment.likes}' : context.l10n.like,
                        tooltip: comment.likedByMe ? context.l10n.unlike : context.l10n.like,
                        color: comment.likedByMe ? scheme.primary : null,
                        onTap: onLike,
                      ),
                      _TextAction(
                        icon: AppIcons.reply,
                        label: context.l10n.reply,
                        tooltip: context.l10n.reply,
                        onTap: onReply,
                      ),
                      const Spacer(),
                      _menu(scheme),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu(ColorScheme scheme) => AppPopupMenuButton<String>(
    tooltip: appL10n.commentOptions,
    enabled: !busy,
    iconSize: 18,
    icon: Icon(AppIcons.moreHorizontal, color: scheme.onSurfaceVariant),
    onSelected: (v) => switch (v) {
      'copy' => onCopy(),
      'delete' => onDelete(),
      'report' => onReport(),
      _ => null,
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'copy',
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(AppIcons.copy),
          title: Text(appL10n.copyText),
        ),
      ),
      PopupMenuItem(
        value: mine ? 'delete' : 'report',
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            mine ? AppIcons.trash2 : AppIcons.flag,
            color: scheme.error,
          ),
          title: Text(
            mine ? appL10n.deleteComment : appL10n.reportComment,
            style: TextStyle(color: scheme.error),
          ),
        ),
      ),
    ],
  );
}

/// A small action under a comment: an icon and a word.
class _TextAction extends StatelessWidget {
  const _TextAction({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(context.corners(99)),
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: context.motion(200),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: Icon(icon, key: ValueKey(icon), size: context.iconSize(16), color: tint),
              ),
              SizedBox(width: context.space(4)),
              Text(
                label,
                style: TextStyle(
                  fontSize: context.text.small,
                  fontWeight: context.weight(700),
                  color: tint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 1)),
    decoration: ShapeDecoration(
      color: color.withValues(alpha: .14),
      shape: context.style.shapeOf(context.corners(99)),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: context.text.small,
        fontWeight: context.weight(700),
        color: color,
      ),
    ),
  );
}
