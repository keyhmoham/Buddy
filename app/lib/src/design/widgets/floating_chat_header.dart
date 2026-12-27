import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import 'app_menu.dart';
import 'chat_parts.dart';
import 'row_parts.dart';

/// The parts that float over the top of a chat: a round [start] one (back), a
/// [child] in the middle (the title, or what selecting and searching needs)
/// and an [end] one (the menu). The page shows through the gaps, so the bar
/// reads as separate pieces. Parts without content are left out, and a chat
/// shows the same shape while selecting or searching.
class FloatingChatPill extends StatelessWidget {
  const FloatingChatPill({
    super.key,
    required this.child,
    this.start,
    this.end,
  });

  /// The bar's height with the space over it.
  static const height = ChatMetrics.header;

  final Widget child;

  /// Content of the island at the start edge (null = no island).
  final Widget? start;

  /// Content of the island at the end edge (null = no island).
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    Widget island(Widget content, {bool fill = false}) => ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: fill ? double.infinity : ChatMetrics.island,
      ),
      child: ChatIsland(child: Center(heightFactor: 1, child: content)),
    );
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          fixedSize: const Size.square(ChatMetrics.island),
          padding: EdgeInsets.zero,
          iconSize: context.iconSize(22),
          foregroundColor: context.palette.icon,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ChatMetrics.side,
            ChatMetrics.islandTop,
            ChatMetrics.side,
            0,
          ),
          child: context.style(ChatProps.bar) == ChatBar.whole
              ? island(
                  Row(
                    children: [?start, Expanded(child: child), ?end],
                  ),
                  fill: true,
                )
              : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (start != null) ...[
                island(start!),
                const SizedBox(width: ChatMetrics.gap),
              ],
              Expanded(child: island(child, fill: true)),
              if (end != null) ...[
                const SizedBox(width: ChatMetrics.gap),
                island(end!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The bar of every chat: back, who it is with and the line beneath, and one
/// menu that holds everything else. [avatarBuilder] supplies the face (an
/// agent's creature or a person's picture).
class FloatingChatHeader extends StatelessWidget {
  const FloatingChatHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.avatarBuilder,
    this.leading,
    this.onRoom,
    this.roomTooltip,
    this.actions = const [],
    this.menu,
    this.onTap,
    this.titleKey,
    this.subtitleKey,
    this.subtitleColor,
  });

  final String title;
  final String subtitle;
  final Widget Function(double size) avatarBuilder;
  final Widget? leading;

  /// Opens the chat's library (files, links, memory): the menu's first row.
  final VoidCallback? onRoom;

  /// What the [onRoom] row says (the library by default).
  final String? roomTooltip;
  final List<Widget> actions;
  final Widget? menu;

  /// Makes the avatar and title one tap target (e.g. open the group's info).
  final VoidCallback? onTap;

  /// Keys of the tappable avatar + title area and of the subtitle line.
  final Key? titleKey;
  final Key? subtitleKey;

  /// Subtitle colour; the muted default unless something is live (typing).
  final Color? subtitleColor;

  /// The menu on the bar's end, with the bar's icon buttons as its first rows.
  Widget? _foldedMenu(BuildContext context) {
    final folded = <MenuAction>[
      if (onRoom != null)
        MenuAction(
          icon: const Icon(AppIcons.folders),
          label: roomTooltip ?? context.l10n.libraryLabel,
          onTap: onRoom!,
        ),
      for (final a in actions)
        if (a is IconButton && a.onPressed != null)
          MenuAction(icon: a.icon, label: a.tooltip ?? '', onTap: a.onPressed!),
    ];
    final m = menu;
    if (m is AppPopupMenuButton) return m.withActions(folded);
    if (m != null || folded.isEmpty) return m;
    return AppPopupMenuButton<Object?>(
      tooltip: MaterialLocalizations.of(context).showMenuTooltip,
      icon: const Icon(AppIcons.more),
      itemBuilder: (_) => [
        for (final a in folded)
          PopupMenuItem<Object?>(
            value: a,
            child: Row(
              children: [
                a.icon,
                SizedBox(width: context.space(12)),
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
    final p = context.palette;
    const size = 40.0;
    final face = Padding(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
      child: LayoutBuilder(
        builder: (context, box) => Row(
        children: [
          // With many actions the title island can get narrower than the
          // avatar; the face then shrinks instead of overflowing.
          SizedBox.square(
            dimension: math.min(size, box.maxWidth),
            child: avatarBuilder(size),
          ),
          Expanded(
            child: ClipRect(
              child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: math.min(10, box.maxWidth - math.min(size, box.maxWidth)),
                end: box.maxWidth > 60 ? context.space(6) : 0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.titleStyle(context).copyWith(height: 1.4),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      key: subtitleKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppRow.subtitleStyle(
                        context,
                      ).copyWith(height: 1.4, color: subtitleColor ?? p.secondary),
                    ),
                ],
              ),
            ),
            ),
          ),
        ],
      ),
      ),
    );
    // The bar stays minimal: its icon buttons (work, routines, calls, search)
    // live in the one menu on its end.
    final endItems = <Widget>[
      for (final action in actions)
        if (action is! IconButton) action,
      ?_foldedMenu(context),
    ];
    return FloatingChatPill(
      start: leading,
      end: endItems.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: endItems),
      child: onTap == null
          ? KeyedSubtree(key: titleKey, child: face)
          : InkWell(key: titleKey, onTap: onTap, child: face),
    );
  }
}
