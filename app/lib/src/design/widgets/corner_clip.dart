import 'package:flutter/widgets.dart';

import '../customization/props/props.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';

/// Cuts [child] to [corners] in the theme's kind of corner: round, smooth or
/// cut off.
class CornerClip extends StatelessWidget {
  const CornerClip({
    super.key,
    required this.corners,
    this.clipBehavior = Clip.antiAlias,
    required this.child,
  });

  final BorderRadiusGeometry corners;
  final Clip clipBehavior;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    // The usual kind has a cheaper way than a path.
    if (style(ShapeProps.corners) == CornerStyle.round) {
      return ClipRRect(
        borderRadius: corners,
        clipBehavior: clipBehavior,
        child: child,
      );
    }
    return ClipPath(
      clipper: ShapeBorderClipper(
        shape: style.shapeOf(corners.resolve(Directionality.of(context))),
      ),
      clipBehavior: clipBehavior,
      child: child,
    );
  }
}
