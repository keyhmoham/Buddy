import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';

/// The outlines and shadows of a theme.
extension StyleShapes on AppStyle {
  /// A box with corners of [radius] in the theme's kind of corner; a pill
  /// from 99 on.
  OutlinedBorder shape(double radius, {BorderSide side = BorderSide.none}) =>
      shapeOf(BorderRadius.circular(radius), side: side);

  OutlinedBorder shapeOf(
    BorderRadius corners, {
    BorderSide side = BorderSide.none,
  }) {
    final cut = this(ShapeProps.corners);
    if (corners.topLeft.x >= 99 && cut != CornerStyle.cut) {
      return StadiumBorder(side: side);
    }
    return switch (cut) {
      CornerStyle.round => RoundedRectangleBorder(
        borderRadius: corners,
        side: side,
      ),
      CornerStyle.smooth => RoundedSuperellipseBorder(
        borderRadius: corners,
        side: side,
      ),
      // Cut deeper, the corners of a low box would meet in its middle.
      CornerStyle.cut => BeveledRectangleBorder(
        borderRadius: _atMost(corners, 14),
        side: side,
      ),
    };
  }

  /// An edge of [width]; none when it is 0.
  BorderSide line(NumberProp width, {Color? color}) {
    final w = this(width);
    return w <= 0
        ? BorderSide.none
        : BorderSide(color: color ?? palette.outline, width: w);
  }

  /// The shadow of a card, a button or something that floats, as strong as
  /// [strength] says. [lift] is how much further it is from the page than the
  /// theme's shadows are for, [near] how much closer, from 0 to 1.
  List<BoxShadow> shadow(
    NumberProp strength, {
    double lift = 0,
    double near = 0,
  }) {
    final a = this(strength);
    if (a <= 0) return const [];
    return [
      BoxShadow(
        color: (this(SurfaceProps.shadowColor) ?? _shadowInk).withValues(
          alpha: (a + lift * .01).clamp(0, 1),
        ),
        blurRadius: this(SurfaceProps.shadowBlur) * (1 - near / 2) + lift,
        offset:
            Offset(this(SurfaceProps.shadowX), this(SurfaceProps.shadowY)) *
            (1 - near),
      ),
    ];
  }

  /// Hard shadows are drawn in ink, soft ones in black.
  Color get _shadowInk =>
      this(SurfaceProps.shadowBlur) == 0 ? palette.ink : Colors.black;

  static BorderRadius _atMost(BorderRadius r, double most) {
    Radius cap(Radius c) => Radius.circular(c.x > most ? most : c.x);
    return BorderRadius.only(
      topLeft: cap(r.topLeft),
      topRight: cap(r.topRight),
      bottomLeft: cap(r.bottomLeft),
      bottomRight: cap(r.bottomRight),
    );
  }
}
