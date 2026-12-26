import 'package:flutter/material.dart';

import '../customization/props/surface_props.dart';
import '../theme/style_context.dart';
import 'design_palette.dart';

/// How solid the surfaces of the theme are, and what lies between a page and
/// an open panel.
abstract final class AppSurfaces {
  static double cardAlphaOf(BuildContext context) =>
      context.style(SurfaceProps.cardOpacity);

  static double overlayAlphaOf(BuildContext context) =>
      context.style(SurfaceProps.overlayOpacity);

  static double blurSigmaOf(BuildContext context) =>
      context.style(SurfaceProps.blur);

  static Color barrierOf(BuildContext context) => context.palette.barrier;

  /// A quiet edge, for a line that is drawn by hand.
  static Color cardBorder(ColorScheme scheme) =>
      scheme.outlineVariant.withValues(alpha: .4);
}
