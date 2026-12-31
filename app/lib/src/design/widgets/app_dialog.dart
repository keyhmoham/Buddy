import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/props/shape_props.dart';
import '../theme/style_context.dart';
import '../tokens/app_surfaces.dart';
import 'glass_surface.dart';

/// Shows [child] in the middle of a wide screen, over the page. A phone gets a
/// sheet instead: use `showAdaptivePanel` or `showAppPicker`, which choose.
Future<T?> showAppDialog<T>(
  BuildContext context,
  Widget child, {
  double maxWidth = 780,
  double maxHeight = 820,
  bool barrierDismissible = true,
}) => Navigator.of(context, rootNavigator: true).push<T>(
  appDialogRoute<T>(context, child, maxWidth: maxWidth, maxHeight: maxHeight, barrierDismissible: barrierDismissible),
);

/// The route of [showAppDialog].
Route<T> appDialogRoute<T>(
  BuildContext context,
  Widget child, {
  double maxWidth = 780,
  double maxHeight = 820,
  bool barrierDismissible = true,
  RouteSettings? settings,
}) => RawDialogRoute<T>(
  settings: settings,
  barrierDismissible: barrierDismissible,
  barrierLabel: context.l10n.close,
  barrierColor: AppSurfaces.barrierOf(context),
  transitionDuration: Duration.zero,
  transitionBuilder: (_, _, _, child) => child,
  pageBuilder: (context, _, _) => Dialog(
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
