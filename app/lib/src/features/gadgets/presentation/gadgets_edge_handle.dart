import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../shared/widgets/edge_bump_painter.dart';
import 'gadget_manager.dart';
import 'gadgets.dart';

/// The gadgets handle: a bump centered on the screen's right edge, on every
/// page of the shell. Tapping it opens the [GadgetManager] — a bottom sheet
/// on phones, a floating panel beside the handle on desktop.
class GadgetsEdgeHandle extends ConsumerWidget {
  const GadgetsEdgeHandle({
    super.key,
    required this.navigatorKey,
    required this.hostContext,
  });
  final GlobalKey<NavigatorState> navigatorKey;

  /// A context under the shell's navigator, kept alive while the manager is
  /// open, used to open a gadget page once the manager closes.
  final BuildContext hostContext;

  static const _width = 28.0, _height = 120.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final gadgets = ref.watch(gadgetsProvider);
    final onScreen = gadgets.manageable.where((g) => gadgets.isOpen(g.id)).length;
    return Positioned.fill(
      child: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Tooltip(
              message: context.l10n.gadgets,
              child: Semantics(
                button: true,
                label: context.l10n.manageGadgets,
                child: Builder(
                  builder: (anchor) => GestureDetector(
                    onTap: () => showGadgetManager(
                      anchor,
                      navigatorKey: navigatorKey,
                      hostContext:
                          navigatorKey.currentContext ?? hostContext,
                    ),
                    behavior: HitTestBehavior.opaque,
                    child: CustomPaint(
                            painter: EdgeBumpPainter(
                              fill: ThemeRoles.selectedFill(context),
                              shadow: scheme.shadow,
                              mirror: Directionality.of(context) == TextDirection.rtl,
                            ),
                            child: SizedBox(
                              width: _width,
                              height: _height,
                              child: Align(
                                alignment: const AlignmentDirectional(.35, 0),
                                child: Badge(
                                  isLabelVisible: onScreen > 0,
                                  smallSize: 7,
                                  backgroundColor:
                                      ThemeRoles.selectedInk(context),
                                  child: Icon(
                                    AppIcons.puzzle,
                                    size: context.iconSize(16),
                                    color: ThemeRoles.selectedInk(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
        ),
      ),
    );
  }
}
