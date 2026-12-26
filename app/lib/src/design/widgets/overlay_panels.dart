import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/theme_surface.dart';
import 'glass_surface.dart';
import 'app_dialog.dart';
import 'app_sheet.dart';
import 'docked_panel.dart';

/// Opens [child] as a bottom sheet on compact widths and as an animated
/// theme-styled [Dialog] bounded by [maxWidth] x [maxHeight] elsewhere.
Future<T?> showAdaptivePanel<T>(
  BuildContext context,
  Widget child, {
  double maxWidth = 780,
  double maxHeight = 820,
  double breakpoint = 600,
  double heightFactor = .94,
}) {
  if (MediaQuery.sizeOf(context).width < breakpoint) {
    return showAppSheet<T>(context, child, heightFactor: heightFactor);
  }
  return showAppDialog<T>(
    context: context,
    frosted: false,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassSurface(
        overlay: true,
        borderRadius: BorderRadius.circular(context.style(ShapeProps.dialog)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: child,
        ),
      ),
    ),
  );
}

/// What a panel that floats over the page sits on, with its shadow.
class FloatingPanelSurface extends StatelessWidget {
  const FloatingPanelSurface({
    super.key,
    required this.child,
    this.elevation = 0,
    this.menu = false,
  });

  final Widget child;
  final double elevation;

  /// A menu is a card over the page, not a page of its own.
  final bool menu;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final corners = BorderRadius.circular(
      style(menu ? ShapeProps.menu : ShapeProps.inner),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: style.shapeOf(corners),
        shadows: style.shadow(SurfaceProps.floatShadow, lift: elevation),
      ),
      child: GlassSurface(
        overlay: true,
        borderRadius: corners,
        color: menu ? context.surfaceColor(SurfaceRole.overlay) : null,
        child: child,
      ),
    );
  }
}

/// Shows [pageBuilder]'s widget as an animated floating panel over the
/// app's shared scrim.
Future<T?> showFloatingDialog<T>(
  BuildContext context, {
  required WidgetBuilder pageBuilder,
  String barrierLabel = 'Close panel',
}) => showAppDialog<T>(
  context: context,
  barrierLabel: barrierLabel,
  frosted: false,
  builder: pageBuilder,
);

/// Opens [child] as a responsive panel: a bottom sheet on compact widths,
/// and a full-height sheet stuck to the trailing edge on wider screens.
///
/// [maxHeight] is unused on desktop — the sheet is the window's full height.
Future<void> showFloatingPanel(
  BuildContext context,
  Widget child, {
  double maxWidth = 1180,
  double maxHeight = 780,
  String barrierLabel = 'Close panel',
}) {
  if (MediaQuery.sizeOf(context).width < Breakpoints.expanded) {
    return showAppSheet<void>(context, child, heightFactor: .94);
  }
  return showDockedPanel<void>(
    context: context,
    width: maxWidth,
    barrierLabel: barrierLabel,
    builder: (_) => child,
  ).then((_) {});
}
