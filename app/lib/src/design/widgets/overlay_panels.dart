
import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_surfaces.dart';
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
        alpha: AppSurfaces.overlayAlphaOf(context),
        borderRadius: BorderRadius.circular(AppShape.cardOf(context)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: child,
        ),
      ),
    ),
  );
}

/// The frosted glass surface every floating panel sits on, matching sheets
/// and dialogs.
class FloatingPanelSurface extends StatelessWidget {
  const FloatingPanelSurface({
    super.key,
    required this.child,
    this.elevation,
    this.color,
  });

  /// The fill; the page's own when null.
  final Color? color;
  final Widget child;
  final double? elevation;

  @override
  Widget build(BuildContext context) {
    final lift = elevation ?? 0;
    final shell = ThemeChrome.floatingShell(context, lift: lift);
    final radius =
        shell.borderRadius ?? BorderRadius.circular(AppShape.cardOf(context));
    return DecoratedBox(
      decoration: shell,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.fromBorderSide(context.surfaceEdge(SurfaceRole.overlay)),
        ),
        child: GlassSurface(
          alpha: AppSurfaces.overlayAlphaOf(context),
          blur: AppSurfaces.blurSigmaOf(context),
          borderRadius: radius is BorderRadius
              ? radius
              : BorderRadius.circular(AppShape.cardOf(context)),
          border: false,
          color: color,
          child: child,
        ),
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
