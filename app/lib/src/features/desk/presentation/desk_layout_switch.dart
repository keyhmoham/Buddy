import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/pane_layout.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import 'compact_desk.dart' show compactDeskWidth;

/// Whether a desk too narrow for the free whiteboard (a phone, or a narrow
/// desk pane) shows it anyway, in place of the widget grid. The person picks
/// it with [DeskLayoutSwitch]; it is kept on this device with the panes'
/// arrangement and holds for every desk: a space room's, a direct chat's and
/// the assistant's.
abstract final class DeskBoardMode {
  static const storageKey = 'desk.narrow.board';

  static PaneLayout get _layout => PaneLayout.instance;

  /// Changes when the person flips the switch (or the saved choice loads).
  static Listenable get listenable => _layout;

  static bool get on => _layout.flag(storageKey);

  static void set(bool value) => _layout.setFlag(storageKey, value);

  static void toggle() => set(!on);

  /// Whether a desk [width] wide shows the grid unless the person asks for
  /// the board: below this the switch is offered.
  static bool narrow(double width) => width < compactDeskWidth;
}

/// The shortcut on a narrow desk that switches it between the widget grid
/// and the free whiteboard (the board a wide desktop desk shows).
class DeskLayoutSwitch extends StatelessWidget {
  const DeskLayoutSwitch({super.key, required this.board, this.onChanged});

  /// The desk shows the whiteboard now.
  final bool board;

  /// Called with the layout asked for. Defaults to [DeskBoardMode.set].
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('desk-layout-switch'),
      elevation: 2,
      color: context.surfaceColor(SurfaceRole.overlay),
      shape: CircleBorder(side: context.surfaceEdge(SurfaceRole.overlay)),
      child: IconButton(
        tooltip: board ? context.l10n.showAsWidgetGrid : context.l10n.showAsWhiteboard,
        onPressed: () => (onChanged ?? DeskBoardMode.set)(!board),
        visualDensity: VisualDensity.compact,
        iconSize: context.iconSize(20),
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          minimumSize: const Size(40, 40),
        ),
        icon: AnimatedSwitcher(
          duration: context.motion(180),
          child: Icon(
            board ? AppIcons.layoutGrid : AppIcons.signature,
            key: ValueKey(board),
          ),
        ),
      ),
    );
  }
}
