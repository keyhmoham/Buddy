import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_surfaces.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sky_ui.dart';
import '../domain/desk_models.dart';
import 'desk_controller.dart';
import 'tool_avatar.dart';
import '../../../design/widgets/soft_card.dart';
import 'compact_board.dart';

/// One widget on the board: the window's compact frontend in its shape,
/// named by its tool, with a menu.
class CompactWidgetTile extends StatelessWidget {
  const CompactWidgetTile({
    super.key,
    required this.window,
    required this.shape,
    required this.size,
    required this.child,
    this.lifted = false,
    this.fresh = false,
    this.onMenu,
  });

  final DeskWindow window;
  final String shape;
  final String size;
  final Widget child;
  final bool lifted;
  final bool fresh;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tool = ToolAvatar.schemeFor(
      window.tool,
      Theme.of(context).brightness,
    );
    final border = boardShape(shape);
    final round = shape == 'circle';
    final pill = shape == 'pill';
    final small = size == 'small' || round;
    final inset = round
        ? 18.0
        : pill
        // (A capsule's ends curve in deep: keep clear of them.)
        ? 34.0
        : 14.0;
    final header = Row(
      children: [
        ToolAvatar(tool: window.tool, name: window.name, size: small ? 22 : 26),
        if (!small) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              window.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ] else
          const Spacer(),
        if (onMenu != null)
          SizedBox(
            width: 28,
            height: 28,
            child: IconButton(
              tooltip: context.l10n.appOptions,
              padding: EdgeInsets.zero,
              iconSize: 18,
              onPressed: onMenu,
              icon: Icon(
                AppIcons.moreHorizontal,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
    final accent = tool.primary;
    return Semantics(
      button: true,
      label: context.l10n.appTapToOpenLongPress(window.label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        decoration: ShapeDecoration(
          shape: border is OutlinedBorder
              ? border.copyWith(
                  side: BorderSide(
                    color: fresh ? accent : AppSurfaces.cardBorder(scheme),
                    width: fresh ? 2 : 1,
                  ),
                )
              : border,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              accent.withValues(alpha: lifted || fresh ? .28 : .16),
              scheme.primary.withValues(alpha: .12),
              scheme.surfaceContainerHighest.withValues(alpha: .45),
            ],
          ),
          shadows: [
            BoxShadow(
              color: accent.withValues(alpha: lifted ? .28 : .12),
              blurRadius: lifted ? 22 : 12,
              offset: Offset(0, lifted ? 10 : 4),
            ),
          ],
        ),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: border),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              inset,
              round || pill ? 14 : 10,
              round || pill ? inset : 8,
              round ? 14 : inset - 2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (round)
                  Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      height: 26,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ToolAvatar(
                            tool: window.tool,
                            name: window.name,
                            size: 20,
                          ),
                          if (onMenu != null)
                            SizedBox(
                              width: 26,
                              height: 26,
                              child: IconButton(
                                tooltip: context.l10n.appOptions,
                                padding: EdgeInsets.zero,
                                iconSize: 16,
                                onPressed: onMenu,
                                icon: const Icon(AppIcons.moreHorizontal),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  SizedBox(height: 26, child: header),
                const SizedBox(height: AppSpacing.xs),
                Expanded(
                  // A glance: taps open the widget, they do not reach in.
                  child: IgnorePointer(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: round ? 0 : 6),
                      child: child,
                    ),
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

/// The full frontend of a window in the sheet, with its title and actions;
/// closes itself when the window closes or is minimized away.
class WindowSheet extends StatelessWidget {
  const WindowSheet({
    required this.controller,
    required this.windowId,
    required this.content,
  });

  final DeskController controller;
  final String windowId;
  final Widget Function(DeskWindow window) content;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final w = controller.state.windows
            .where((x) => x.id == windowId)
            .firstOrNull;
        if (w == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).maybePop();
          });
          return const SizedBox(height: 120);
        }
        final scheme = Theme.of(context).colorScheme;
        final subtitle = [
          if (w.argsSummary.isNotEmpty) w.argsSummary,
        ].join('  ·  ');
        final pinned = controller.isPinned(w);
        // Host [showAppSheet] sizes the chrome; fill whatever height it gives.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md + 4,
                0,
                AppSpacing.xs,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  ToolAvatar(tool: w.tool, name: w.name, size: 34),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          w.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  if (pinned)
                    SoftMetaChip(
                      label: context.l10n.pinned,
                      icon: AppIcons.pinFilled,
                      accent: scheme.primary,
                    ),
                  IconButton(
                    tooltip: pinned ? context.l10n.unpin : context.l10n.pinToThePinnedDesk,
                    onPressed: () => controller.togglePin(w),
                    icon: Icon(
                      pinned ? AppIcons.pinFilled : AppIcons.pin,
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.minimize,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(AppIcons.minus),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppSurfaces.cardBorder(scheme)),
            Expanded(child: content(w)),
          ],
        );
      },
    );
  }
}

/// A widget's options: its size and shape, open, pin, delete.
class WidgetMenu extends StatefulWidget {
  const WidgetMenu({
    required this.window,
    required this.shape,
    required this.size,
    required this.pinned,
    required this.onLook,
    required this.onOpen,
    required this.onPin,
    required this.onClose,
  });

  final DeskWindow window;
  final String shape;
  final String size;
  final bool pinned;
  final void Function(String shape, String size) onLook;
  final VoidCallback onOpen;
  final VoidCallback onPin;
  final VoidCallback onClose;

  @override
  State<WidgetMenu> createState() => _WidgetMenuState();
}

class _WidgetMenuState extends State<WidgetMenu> {
  late String _shape = widget.shape;
  late String _size = widget.size;

  static const _sizeLabels = {
    'small': 'Small',
    'medium': 'Medium',
    'large': 'Large',
  };
  static const _shapeLabels = {
    'card': 'Card',
    'squircle': 'Squircle',
    'pill': 'Pill',
    'circle': 'Circle',
    'leaf': 'Leaf',
  };

  void _set({String? shape, String? size}) {
    setState(() {
      _shape = shape ?? _shape;
      _size = size ?? _size;
      // A circle is one cell; a bigger widget leaves the circle.
      if (shape == 'circle') _size = 'small';
      if (size != null && size != 'small' && _shape == 'circle') {
        _shape = 'card';
      }
    });
    widget.onLook(_shape, _size);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final maxH = MediaQuery.sizeOf(context).height * .72;
    final subtitle = [
      if (widget.window.argsSummary.isNotEmpty) widget.window.argsSummary,
    ].join('  ·  ');
    Widget label(String title) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: EyebrowLabel(title),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        4,
        AppSpacing.md + 4,
        AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftCard(
              showOrb: false,
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  ToolAvatar(
                    tool: widget.window.tool,
                    name: widget.window.name,
                    size: 40,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.window.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle.isEmpty ? context.l10n.boardWidget : subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SoftMetaChip(label: context.l10n.data(_sizeLabels[_size] ?? _size)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label(context.l10n.size),
                    SegmentedChoice<String>(
                      choices: {
                        for (final s in DeskCompact.sizes)
                          s: context.l10n.data(_sizeLabels[s]!),
                      },
                      value: _size,
                      onChanged: (v) => _set(size: v),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    label(context.l10n.shape),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: DeskCompact.shapes.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpacing.sm - 2),
                        itemBuilder: (context, i) {
                          final s = DeskCompact.shapes[i];
                          final selected = s == _shape;
                          return Semantics(
                            button: true,
                            selected: selected,
                            label: context.l10n.data(_shapeLabels[s]!),
                            child: InkWell(
                              customBorder: boardShape(s),
                              onTap: () => _set(shape: s),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                                width: s == 'pill' ? 76 : 64,
                                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                                decoration: softSurfaceDecoration(
                                  scheme,
                                  accent: scheme.primary,
                                  radius: 14,
                                  selected: selected,
                                  context: context,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: s == 'pill' ? 44 : 28,
                                      height: 28,
                                      decoration: ShapeDecoration(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant
                                                  .withValues(alpha: .35),
                                        shape: boardShape(s),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      context.l10n.data(_shapeLabels[s]!),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelSmall?.copyWith(
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected
                                            ? scheme.onPrimaryContainer
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpen();
                    },
                    icon: const Icon(AppIcons.maximize2, size: 18),
                    label: Text(context.l10n.open),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm - 2),
                IconButton.filledTonal(
                  tooltip: widget.pinned ? context.l10n.unpin : context.l10n.pin,
                  onPressed: () {
                    widget.onPin();
                    Navigator.of(context).pop();
                  },
                  icon: Icon(
                    widget.pinned ? AppIcons.pinFilled : AppIcons.pin,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  tooltip: context.l10n.deleteWindow,
                  style: IconButton.styleFrom(
                    foregroundColor: scheme.error,
                    backgroundColor: scheme.errorContainer.withValues(
                      alpha: .55,
                    ),
                  ),
                  onPressed: () {
                    widget.onClose();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(AppIcons.trash2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
