import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/capitalized.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/surface_box.dart';
import '../widgets/avatar.dart';
import 'post_links.dart';
import 'rich_post_blocks.dart';
import 'rich_post_inline.dart';

class CalloutCard extends StatelessWidget {
  const CalloutCard({
    super.key,
    required this.tone,
    required this.lines,
    this.onLinkTap,
    this.headers = const {},
    this.resolveUrl,
  });

  final String tone;
  final List<List<InlineToken>> lines;
  final Future<void> Function(String)? onLinkTap;
  final Map<String, String> headers;
  final String Function(String url)? resolveUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (tone) {
      'warning' || 'caution' => scheme.tertiary,
      'important' => scheme.error,
      _ => scheme.primary,
    };
    final label = tone.isEmpty ? context.l10n.note : capitalized(tone);
    return Container(
      padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 10)),
      decoration: sideLineBox(fill: color.withValues(alpha: .08), corners: context.corners(12), line: color),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: context.text.small,
              fontWeight: context.weight(700),
              letterSpacing: 0.4,
              color: color,
            ),
          ),
          for (final line in lines)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 2)),
              child: Text.rich(inline(context, line, onLinkTap: onLinkTap, headers: headers, resolveUrl: resolveUrl)),
            ),
        ],
      ),
    );
  }
}

/// Renders a `:::card` directive as a themed info card.
class InfoCard extends StatelessWidget {
  const InfoCard(this.card, {super.key});
  final PostCard card;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, title) = switch (card.kind) {
      CardKind.user => (AppIcons.person, AppColors.cyanOf(context), appL10n.data('Person')),
      CardKind.agent => (AppIcons.bot, AppColors.primaryOf(context), appL10n.data('Agent')),
      CardKind.tool => (AppIcons.layoutGrid, AppColors.warningOf(context), 'App'),
      CardKind.space => (AppIcons.hub, AppColors.successOf(context), appL10n.data('Workspace')),
    };
    return Container(
      width: double.infinity,
      padding: context.insets(const EdgeInsets.all(12)),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: .08),
        shape: context.style.shapeOf(context.corners(16), side: BorderSide(color: color.withValues(alpha: .35))),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: ShapeDecoration(
              color: color.withValues(alpha: .16),
              shape: context.style.shapeOf(context.corners(12)),
            ),
            child: Icon(icon, size: context.iconSize(20), color: color),
          ),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: SectionTitle.styleOf(context, color: color)),
                SizedBox(height: context.space(2)),
                Text(
                  card.target,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(600)),
                ),
              ],
            ),
          ),
          Icon(AppIcons.chevronForward, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

/// A feed post shared into a chat (a `:::post` directive): a "Forwarded
/// from" tag naming its author, who opens on a tap, over the post itself.
class ForwardedPost extends StatelessWidget {
  const ForwardedPost(this.data, {super.key, required this.child});
  final Map<String, dynamic> data;

  /// The post itself.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final authorId = '${data['author_id'] ?? ''}';
    final handle = '${data['handle'] ?? ''}';
    final name = '${data['name'] ?? ''}'.isNotEmpty
        ? '${data['name']}'
        : handle.isNotEmpty
        ? '@$handle'
        : context.l10n.aPost3;
    return Container(
      width: double.infinity,
      padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 6)),
      decoration: sideLineBox(
        fill: context.surfaceColor(SurfaceRole.inset),
        corners: context.corners(16),
        line: scheme.primary,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ForwardedTag(
            name: name,
            handle: handle,
            avatar: '${data['avatar'] ?? ''}',
            authorId: authorId,
            onTap: authorId.isEmpty ? null : () => PostLinks.open(context, authorId, handle),
          ),
          SizedBox(height: context.space(8)),
          child,
        ],
      ),
    );
  }
}

/// The "Forwarded from" tag of a shared post: the original author's picture
/// and name; tapping it opens their profile.
class ForwardedTag extends StatelessWidget {
  const ForwardedTag({
    super.key,
    required this.name,
    this.handle = '',
    this.avatar = '',
    this.authorId = '',
    this.onTap,
  });
  final String name;
  final String handle;
  final String avatar;
  final String authorId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: onTap == null ? '' : context.l10n.openNamed(handle.isEmpty ? name : '@$handle'),
      child: Material(
        color: scheme.primary.withValues(alpha: .1),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(4, 3, 10, 3)),
            child: Row(
              children: [
                AppAvatar(name, size: 20, avatar: avatar, identity: HaloRingCache.person(authorId)),
                SizedBox(width: context.space(6)),
                Icon(AppIcons.forwardTo, size: context.iconSize(14), color: scheme.primary),
                SizedBox(width: context.space(4)),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: context.l10n.forwardedFrom2,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        TextSpan(
                          text: name,
                          style: TextStyle(color: scheme.primary, fontWeight: context.weight(700)),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.label),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
