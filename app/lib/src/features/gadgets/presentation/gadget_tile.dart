import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../data/gadgets_api.dart';
import 'gadgets.dart';

/// One gadget: its mark, name and where it lives, its state on screen, a
/// primary action (show / minimise / open) and a menu.
class GadgetTile extends StatelessWidget {
  const GadgetTile({
    super.key,
    required this.gadget,
    required this.mode,
    required this.mine,
    required this.onPrimary,
    this.onOpenPage,
    this.onRemove,
  });

  final GadgetInfo gadget;

  /// Null for a page gadget (no gadget).
  final GadgetMode? mode;
  final bool mine;
  final VoidCallback onPrimary;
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
    final l = context.l10n;
    final (state, icon, tip) = switch (mode) {
      GadgetMode.open => (l.onScreen, AppIcons.minus, l.minimise),
      GadgetMode.docked => (l.minimised, AppIcons.maximize2, l.data('Show on screen')),
      null => ('', AppIcons.externalLink, l.data('Open')),
    };
    return AppRow(
      leading: IconTile(gadget.appWide ? AppIcons.puzzle : AppIcons.miniApps),
      title: gadget.name.isEmpty ? l.untitledGadget : gadget.name,
      subtitle: Text(
        [if (state.isNotEmpty) state, if (gadget.description.isNotEmpty) gadget.description else _where].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppRow.subtitleStyle(context),
      ),
      onTap: onPrimary,
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundAction(icon: icon, tooltip: tip, iconSize: 20, onPressed: onPrimary),
          if (mode != null || (mine && onRemove != null))
            AppPopupMenuButton<VoidCallback>(
              tooltip: l.more,
              icon: Icon(AppIcons.more, size: context.iconSize(20), color: context.palette.secondary),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                if (onOpenPage != null && mode != null) menuItem(onOpenPage!, AppIcons.externalLink, l.openAsPage),
                if (mine && onRemove != null) menuItem(onRemove!, AppIcons.trash2, l.remove, danger: true),
              ],
            ),
        ],
      ),
    );
  }
}
