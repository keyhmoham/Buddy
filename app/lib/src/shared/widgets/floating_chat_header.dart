import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_shape.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_surfaces.dart';
import 'glass_surface.dart';
import 'overlay_panels.dart' show AppPopupMenuButton, MenuAction;

/// The glass islands that float over the top of a chat, Telegram style: a
/// round [start] island (back, library), a [child] island in the middle (the
/// title, or what selecting / searching needs) and an [end] island (actions).
/// The page shows through the gaps, so the bar reads as separate pieces and
/// not one long pill. Islands without content are left out, and a chat shows
/// the same shape while selecting or searching.
///
/// [collapse] runs 0 (expanded) → 1 (collapsed); the glass gets denser as the
/// bar shrinks so messages scrolling under it stay out of the way of its text.
class FloatingChatPill extends StatelessWidget {
  const FloatingChatPill({
    super.key,
    required this.height,
    required this.child,
    this.collapse = 1,
    this.start,
    this.end,
  });

  /// Gap between two islands.
  static const gap = 6.0;

  final double height;
  final double collapse;
  final Widget child;

  /// Content of the island at the start edge (null = no island).
  final Widget? start;

  /// Content of the island at the end edge (null = no island).
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final top = 4 + 2 * (1 - collapse);
    final inner = height - top - 4;
    Widget island(Widget content, {bool round = false}) => ConstrainedBox(
      constraints: BoxConstraints(minWidth: round ? inner : 0),
      child: GlassSurface(
        alpha: AppSurfaces.cardAlphaOf(context) * (0.5 + 0.45 * collapse),
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: round ? 0 : 4),
          child: Center(heightFactor: 1, child: content),
        ),
      ),
    );
    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, top, 8, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (start != null) ...[
              island(start!, round: true),
              const SizedBox(width: gap),
            ],
            Expanded(child: island(child)),
            if (end != null) ...[
              const SizedBox(width: gap),
              island(end!, round: true),
            ],
          ],
        ),
      ),
    );
  }
}

/// Collapsing app bar shared by agent, person and messenger chats.
/// [avatarBuilder] supplies the face (the agent's creature vs the peer's
/// picture).
///
/// It is the floating pill of the Decillion chats: the avatar and subtitle
/// shrink away as [collapse] goes 0 → 1, leaving a slim bar with the avatar,
/// the title and the actions.
class FloatingChatHeader extends StatelessWidget {
  const FloatingChatHeader({
    super.key,
    required this.height,
    required this.collapse,
    required this.title,
    required this.subtitle,
    required this.avatarBuilder,
    this.leading,
    this.onRoom,
    this.actions = const [],
    this.menu,
    this.onTap,
    this.titleKey,
    this.subtitleKey,
    this.subtitleColor,
    this.subtitleWhenTight = false,
    this.pinSubtitle = false,
  });

  final double height;
  final double collapse;
  final String title;
  final String subtitle;
  final Widget Function(double size) avatarBuilder;
  final Widget? leading;
  final VoidCallback? onRoom;
  final List<Widget> actions;
  final Widget? menu;

  /// Makes the avatar and title one tap target (e.g. open the group's info).
  final VoidCallback? onTap;

  /// Keys of the tappable avatar + title area and of the subtitle line.
  final Key? titleKey;
  final Key? subtitleKey;

  /// Subtitle colour; the muted default unless something is live (typing).
  final Color? subtitleColor;

  /// On a narrow screen the Decillion bar shows only avatar and title. A chat whose subtitle
  /// carries live state (typing, members) keeps it, and the bar shrinks a little less.
  final bool subtitleWhenTight;

  /// Keeps the subtitle on screen however far the bar has collapsed (something is happening).
  final bool pinSubtitle;

  /// The menu on the bar's end, with the bar's icon buttons as its first rows.
  Widget? _foldedMenu(BuildContext context) {
    final folded = <MenuAction>[
      for (final a in actions)
        if (a is IconButton && a.onPressed != null)
          MenuAction(icon: a.icon, label: a.tooltip ?? '', onTap: a.onPressed!),
    ];
    final m = menu;
    if (m is AppPopupMenuButton) return m.withActions(folded);
    if (m != null || folded.isEmpty) return m;
    return AppPopupMenuButton<Object?>(
      tooltip: MaterialLocalizations.of(context).showMenuTooltip,
      icon: const Icon(Icons.more_vert_rounded),
      itemBuilder: (_) => [
        for (final a in folded)
          PopupMenuItem<Object?>(
            value: a,
            child: Row(
              children: [
                a.icon,
                const SizedBox(width: 12),
                Flexible(child: Text(a.label)),
              ],
            ),
          ),
      ],
      onSelected: (v) => (v as MenuAction).onTap(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.maxWidth < 420;
        final keep = tight && subtitleWhenTight;
        final size = keep
            ? 44.0 - 8 * collapse
            : tight
            ? 36.0
            : 92.0 + (36.0 - 92.0) * collapse;
        final subtitleOpacity = pinSubtitle
            ? 1.0
            : tight && !keep
            ? 0.0
            : (1 - collapse * 1.35).clamp(0.0, 1.0);
        final titleSize = keep
            ? 16.0 - collapse
            : tight
            ? 15.0
            : 17.0 - 2.5 * collapse;
        final face = Row(
          children: [
            // Flexible: with many actions the title island can get narrower
            // than the avatar; the face then shrinks instead of overflowing.
            Flexible(
              child: SizedBox.square(
                dimension: size,
                child: avatarBuilder(size),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.2,
                      ),
                    ),
                    if (subtitleOpacity > 0.05)
                      Opacity(
                        opacity: subtitleOpacity,
                        child: Text(
                          subtitle,
                          key: subtitleKey,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.15,
                            color: subtitleColor ?? scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
        final startItems = <Widget>[
          if (onRoom != null)
            IconButton(
              tooltip: context.l10n.libraryLabel,
              visualDensity: VisualDensity.compact,
              onPressed: onRoom,
              icon: const Icon(Icons.menu_rounded, size: 20),
            ),
          ?leading,
        ];
        // The bar stays minimal: its icon buttons (work history, routines, calls, search) live in the one menu on its end.
        final endItems = <Widget>[
          for (final action in actions)
            if (action is! IconButton)
              IconButtonTheme(
                data: const IconButtonThemeData(
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                child: action,
              ),
          ?_foldedMenu(context),
        ];
        return FloatingChatPill(
          height: height,
          collapse: collapse,
          start: startItems.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: startItems),
          end: endItems.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: endItems),
          child: onTap == null
              ? KeyedSubtree(key: titleKey, child: face)
              : InkWell(
                  key: titleKey,
                  borderRadius: BorderRadius.circular(AppSpacing.sm),
                  onTap: onTap,
                  child: face,
                ),
        );
      },
    );
  }
}
