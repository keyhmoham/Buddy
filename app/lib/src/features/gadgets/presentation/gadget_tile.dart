import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_parts.dart';
import '../data/gadgets_api.dart';
import 'gadgets.dart';

class GadgetSectionLabel extends StatelessWidget {
  const GadgetSectionLabel({super.key, required this.icon, required this.label, required this.hint});

  final IconData icon;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(6, 12, 6, 6)),
      child: Row(
        children: [
          Icon(icon, size: context.iconSize(14), color: scheme.primary),
          SizedBox(width: context.space(6)),
          Text(label, style: SectionTitle.styleOf(context)),
          SizedBox(width: context.space(8)),
          Expanded(
            child: Text(
              hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// One gadget: its mark, name and where it lives, its state on screen, a
/// primary action (show / minimise / open) and a menu.
class GadgetTile extends StatelessWidget {
  const GadgetTile({
    super.key,
    required this.gadget,
    required this.mode,
    required this.mine,
    required this.onPrimary,
    this.onMinimise,
    this.onOpenPage,
    this.onRemove,
  });

  final GadgetInfo gadget;

  /// Null for a page gadget (no gadget).
  final GadgetMode? mode;
  final bool mine;
  final VoidCallback onPrimary;
  final VoidCallback? onMinimise;
  final VoidCallback? onOpenPage;
  final VoidCallback? onRemove;

  String get _where {
    if (gadget.appWide) return appL10n.floatsOverHome;
    return switch (gadget.placement) {
      GadgetPlacement.page => appL10n.ownPage,
      _ => appL10n.floatsOnWorkspace,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppShape.innerOf(context));
    final (String status, Color tone) = switch (mode) {
      GadgetMode.open => (appL10n.data('On screen'), AppColors.successOf(context)),
      GadgetMode.docked => (appL10n.data('Minimised'), scheme.primary),
      null => (appL10n.data('Page'), scheme.primary),
    };
    final (IconData primaryIcon, String primaryTip) = switch (mode) {
      GadgetMode.open => (AppIcons.minus, appL10n.data('Minimise')),
      null => (AppIcons.externalLink, appL10n.data('Open')),
      GadgetMode.docked => (AppIcons.maximize2, appL10n.data('Show on screen')),
    };
    final onScreen = mode == GadgetMode.open;

    final menu = <PopupMenuEntry<String>>[
      if (onMinimise != null) PopupMenuItem(value: 'minimise', child: _MenuRow(AppIcons.minus, context.l10n.minimise)),
      if (onOpenPage != null && mode != null)
        PopupMenuItem(value: 'page', child: _MenuRow(AppIcons.externalLink, context.l10n.openAsPage)),
      if (mine && onRemove != null) ...[
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'remove',
          child: _MenuRow(AppIcons.trash2, context.l10n.remove, color: scheme.error),
        ),
      ],
    ];

    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 3)),
      child: Material(
        color: onScreen ? ThemeRoles.selectedFill(context) : context.surfaceColor(SurfaceRole.inset),
        shape: context.style.shapeOf(
          radius,
          side: BorderSide(
            color: onScreen
                ? ThemeRoles.selectedInk(context).withValues(alpha: .35)
                : scheme.outlineVariant.withValues(alpha: .5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPrimary,
          child: Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(10, 10, 4, 10)),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: context.iconWellDecoration(size: 40),
                  child: Icon(
                    gadget.appWide ? AppIcons.puzzle : AppIcons.miniApps,
                    size: context.iconSize(20),
                    color: scheme.primary,
                  ),
                ),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gadget.name.isEmpty ? context.l10n.untitledGadget : gadget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.body),
                      ),
                      if (gadget.description.isNotEmpty) ...[
                        SizedBox(height: context.space(2)),
                        Text(
                          gadget.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                        ),
                      ],
                      SizedBox(height: context.space(6)),
                      Wrap(
                        spacing: context.space(6),
                        runSpacing: context.space(4),
                        children: [
                          _Meta(label: status, color: tone, dot: onScreen),
                          _Meta(label: _where, color: scheme.onSurfaceVariant),
                          if (gadget.web) _Meta(label: context.l10n.web, color: scheme.tertiary),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: primaryTip,
                  visualDensity: VisualDensity.compact,
                  onPressed: onPrimary,
                  icon: Icon(primaryIcon, size: context.iconSize(18)),
                ),
                if (menu.isNotEmpty)
                  AppPopupMenuButton<String>(
                    tooltip: context.l10n.more,
                    icon: Icon(AppIcons.more, size: context.iconSize(20)),
                    itemBuilder: (_) => menu,
                    onSelected: (v) {
                      switch (v) {
                        case 'minimise':
                          onMinimise?.call();
                        case 'page':
                          onOpenPage?.call();
                        case 'remove':
                          onRemove?.call();
                      }
                    },
                  )
                else
                  SizedBox(width: context.space(6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label, {this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: context.iconSize(18), color: color),
      SizedBox(width: context.space(10)),
      Text(label, style: TextStyle(color: color)),
    ],
  );
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.color, this.dot = false});

  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 3)),
    decoration: context.metaChipDecoration(accent: color),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[Icon(AppIcons.circle, size: context.iconSize(6), color: color), SizedBox(width: context.space(5))],
        Text(
          label,
          style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700), color: color),
        ),
      ],
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 18, vertical: 24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: context.iconWellDecoration(size: 52),
            child: Icon(icon, size: context.iconSize(24), color: scheme.primary),
          ),
          SizedBox(height: context.space(12)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.body),
          ),
          SizedBox(height: context.space(6)),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...[SizedBox(height: context.space(12)), action!],
        ],
      ),
    );
  }
}
