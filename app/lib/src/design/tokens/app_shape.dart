import 'package:flutter/widgets.dart';

import '../customization/props/shape_props.dart';
import '../theme/style_context.dart';

/// The corners of the design. The numbers are its own; the methods give those
/// of the theme that is on.
abstract final class AppShape {
  /// Dialogs, sheets and floating panels.
  static const card = 28.0;

  /// Cards of rows.
  static const inner = 20.0;

  /// Boxes inside a card.
  static const control = 16.0;

  static double innerOf(BuildContext context) =>
      context.style(ShapeProps.inner);
  static double controlOf(BuildContext context) =>
      context.style(ShapeProps.control);

  /// Corners that are [radius] in the design, see [StyleContext.corner].
  static double resolve(BuildContext context, double radius) =>
      context.corner(radius);

  static BorderRadius borderRadius(BuildContext context, double radius) =>
      context.corners(radius);
}
