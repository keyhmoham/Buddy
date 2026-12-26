import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../domain/desk_board.dart';
import 'board_palette.dart';

/// What the pointer does on the whiteboard.
enum BoardTool {
  select('Select', AppIcons.navigation, 'V'),
  hand('Pan', AppIcons.hand, 'H'),
  note('Note card', AppIcons.stickyNote, 'N'),
  shape('Shape', AppIcons.shapes, 'R'),
  text('Text', AppIcons.type, 'T'),
  arrow('Arrow', AppIcons.arrowUpRight, 'A'),
  pen('Pen', AppIcons.pencilLine, 'P');

  const BoardTool(this.label, this.icon, this.key);
  final String label;
  final IconData icon;
  final String key;
}

IconData shapeIcon(String shape) => switch (shape) {
  'round' => AppIcons.squareRoundCorner,
  'ellipse' => AppIcons.circle,
  'diamond' => AppIcons.gem,
  'triangle' => AppIcons.triangle,
  'hexagon' => AppIcons.hexagon,
  _ => AppIcons.square,
};

/// A coloured dot of the palette.
class BoardSwatch extends StatelessWidget {
  const BoardSwatch({
    super.key,
    required this.name,
    this.selected = false,
    this.size = 20,
  });

  final String name;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = BoardInk.of(scheme, name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ink.strong,
        border: Border.all(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2.5 : 1,
        ),
      ),
    );
  }
}

/// The popup of palette colours.
class BoardColorMenu extends StatelessWidget {
  const BoardColorMenu({
    super.key,
    required this.value,
    required this.onSelected,
    this.tooltip = 'Color',
  });

  final String value;
  final ValueChanged<String> onSelected;
  final String tooltip;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: tooltip,
    onSelected: onSelected,
    padding: EdgeInsets.zero,
    itemBuilder: (_) => [
      PopupMenuItem<String>(
        enabled: false,
        padding: context.insets(const EdgeInsets.all(10)),
        child: SizedBox(
          width: 196,
          child: Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              for (final c in DeskBoardVocabulary.colors)
                InkResponse(
                  key: ValueKey('board-color-$c'),
                  radius: 18,
                  onTap: () => Navigator.of(context).pop(c),
                  child: BoardSwatch(name: c, selected: c == value, size: 26),
                ),
            ],
          ),
        ),
      ),
    ],
    child: Padding(
      padding: context.insets(const EdgeInsets.all(8)),
      child: BoardSwatch(name: value, size: 22),
    ),
  );
}

/// A small icon button for the board's bars.
class BoardBarButton extends StatelessWidget {
  const BoardBarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.selected = false,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      visualDensity: VisualDensity.compact,
      iconSize: context.iconSize(20),
      style: IconButton.styleFrom(
        foregroundColor: danger ? scheme.error : scheme.onSurfaceVariant,
        backgroundColor: selected ? scheme.primaryContainer : null,
        minimumSize: const Size(36, 36),
      ),
      icon: Icon(
        icon,
        color: selected ? scheme.onPrimaryContainer : null,
      ),
    );
  }
}

/// The bar of tools along the bottom of the whiteboard.
class BoardToolbar extends StatelessWidget {
  const BoardToolbar({
    super.key,
    required this.tool,
    required this.onTool,
    required this.shape,
    required this.onShape,
    required this.color,
    required this.onColor,
    required this.apps,
  });

  final BoardTool tool;
  final ValueChanged<BoardTool> onTool;
  final String shape;
  final ValueChanged<String> onShape;
  final String color;
  final ValueChanged<String> onColor;

  /// The menu of the desk's windows (the whiteboard's mini-apps).
  final Widget apps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: context.surfaceColor(SurfaceRole.overlay),
      shape: StadiumBorder(side: context.surfaceEdge(SurfaceRole.overlay)),
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 4)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in BoardTool.values)
              if (t == BoardTool.shape)
                PopupMenuButton<String>(
                  key: const ValueKey('board-tool-shape'),
                  tooltip: context.l10n.shape2(t.key),
                  onSelected: (s) {
                    onShape(s);
                    onTool(BoardTool.shape);
                  },
                  itemBuilder: (_) => [
                    for (final s in DeskBoardVocabulary.shapes)
                      PopupMenuItem(
                        value: s,
                        child: Row(
                          children: [
                            Icon(shapeIcon(s), size: context.iconSize(20)),
                            SizedBox(width: context.space(12)),
                            Text(s[0].toUpperCase() + s.substring(1)),
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tool == BoardTool.shape
                          ? scheme.primaryContainer
                          : null,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      shapeIcon(shape),
                      size: context.iconSize(20),
                      color: tool == BoardTool.shape
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                BoardBarButton(
                  key: ValueKey('board-tool-${t.name}'),
                  icon: t.icon,
                  tooltip: '${appL10n.data(t.label)} (${t.key})',
                  selected: tool == t,
                  onPressed: () => onTool(t),
                ),
            SizedBox(width: context.space(2)),
            SizedBox(
              height: 22,
              child: VerticalDivider(color: scheme.outlineVariant, width: 10),
            ),
            BoardColorMenu(
              value: color,
              onSelected: onColor,
              tooltip: context.l10n.colorForNewThings,
            ),
            apps,
          ],
        ),
      ),
    );
  }
}

/// The bar over the selected things: color, look, and what to do with them.
class BoardContextBar extends StatelessWidget {
  const BoardContextBar({
    super.key,
    required this.items,
    required this.onChange,
    required this.onDelete,
    required this.onDuplicate,
    required this.onFront,
    required this.onLabel,
  });

  final List<DeskItem> items;

  /// Replaces each selected item with `f(item)`.
  final void Function(DeskItem Function(DeskItem item) f) onChange;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final VoidCallback onFront;

  /// Edits a single arrow's label.
  final VoidCallback onLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final one = items.length == 1 ? items.first : null;
    final color = items.map((i) => i.color).toSet().length == 1
        ? items.first.color
        : '';
    final withText = items.any((i) => i.isBox);
    Widget divider() => SizedBox(
      height: 22,
      child: VerticalDivider(color: scheme.outlineVariant, width: 10),
    );
    return Material(
      elevation: 3,
      color: context.surfaceColor(SurfaceRole.overlay),
      shape: StadiumBorder(side: context.surfaceEdge(SurfaceRole.overlay)),
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BoardColorMenu(
              value: color.isEmpty ? 'gray' : color,
              onSelected: (c) => onChange((i) => i.copyWith(color: c)),
            ),
            if (one != null && one.isShape) ...[
              PopupMenuButton<String>(
                tooltip: context.l10n.shape,
                onSelected: (s) => onChange((i) => i.copyWith(shape: s)),
                itemBuilder: (_) => [
                  for (final s in DeskBoardVocabulary.shapes)
                    PopupMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          Icon(shapeIcon(s), size: context.iconSize(20)),
                          SizedBox(width: context.space(12)),
                          Text(s),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: context.insets(const EdgeInsets.all(8)),
                  child: Icon(shapeIcon(one.shape), size: context.iconSize(20)),
                ),
              ),
              BoardBarButton(
                icon: one.fill == 'solid'
                    ? AppIcons.paintBucket
                    : one.fill == 'none'
                    ? AppIcons.squareDashed
                    : AppIcons.droplet,
                tooltip: 'Fill: ${one.fill.isEmpty ? 'soft' : one.fill}',
                onPressed: () => onChange(
                  (i) => i.copyWith(
                    fill: switch (i.fill) {
                      'solid' => 'none',
                      'none' => 'soft',
                      _ => 'solid',
                    },
                  ),
                ),
              ),
            ],
            if (one != null && one.isArrow) ...[
              BoardBarButton(
                icon: switch (one.path) {
                  'curved' => AppIcons.signature,
                  'elbow' => AppIcons.cornerUpRight,
                  _ => AppIcons.minus,
                },
                tooltip: 'Line: ${one.path.isEmpty ? 'straight' : one.path}',
                onPressed: () => onChange(
                  (i) => i.copyWith(
                    path: switch (i.path) {
                      'straight' || '' => 'curved',
                      'curved' => 'elbow',
                      _ => 'straight',
                    },
                  ),
                ),
              ),
              BoardBarButton(
                icon: switch (one.dash) {
                  'dashed' => AppIcons.moreHorizontal,
                  'dotted' => AppIcons.gripVertical,
                  _ => AppIcons.minus,
                },
                tooltip: 'Style: ${one.dash.isEmpty ? 'solid' : one.dash}',
                onPressed: () => onChange(
                  (i) => i.copyWith(
                    dash: switch (i.dash) {
                      'solid' || '' => 'dashed',
                      'dashed' => 'dotted',
                      _ => 'solid',
                    },
                  ),
                ),
              ),
              BoardBarButton(
                icon: one.head == 'none'
                    ? AppIcons.minus
                    : AppIcons.arrowRight,
                tooltip: one.head == 'none' ? context.l10n.addArrowhead : context.l10n.noArrowhead,
                onPressed: () => onChange(
                  (i) => i.copyWith(head: i.head == 'none' ? 'arrow' : 'none'),
                ),
              ),
              BoardBarButton(
                icon: AppIcons.tag,
                tooltip: context.l10n.label,
                onPressed: onLabel,
              ),
            ],
            if (withText) ...[
              BoardBarButton(
                icon: AppIcons.aArrowDown,
                tooltip: context.l10n.smallerText,
                onPressed: () => onChange(
                  (i) => i.isBox
                      ? i.copyWith(
                          fontSize: ((i.fontSize > 0 ? i.fontSize : (i.isText ? 18 : 15)) - 2)
                              .clamp(8, 96)
                              .toDouble(),
                        )
                      : i,
                ),
              ),
              BoardBarButton(
                icon: AppIcons.aArrowUp,
                tooltip: context.l10n.largerText,
                onPressed: () => onChange(
                  (i) => i.isBox
                      ? i.copyWith(
                          fontSize: ((i.fontSize > 0 ? i.fontSize : (i.isText ? 18 : 15)) + 2)
                              .clamp(8, 96)
                              .toDouble(),
                        )
                      : i,
                ),
              ),
            ],
            divider(),
            BoardBarButton(
              key: const ValueKey('board-front'),
              icon: AppIcons.bringToFront,
              tooltip: context.l10n.bringToFront,
              onPressed: onFront,
            ),
            BoardBarButton(
              key: const ValueKey('board-duplicate'),
              icon: AppIcons.copy,
              tooltip: context.l10n.duplicateCtrlD,
              onPressed: onDuplicate,
            ),
            BoardBarButton(
              key: const ValueKey('board-delete'),
              icon: AppIcons.trash2,
              tooltip: context.l10n.delete2,
              danger: true,
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
