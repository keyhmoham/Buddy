import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';

/// Reads the design in the place it is used in.
///
/// Pages are laid out in the numbers of the app's own design; these turn such
/// a number into the one of the theme that is on. Without a theme each of
/// them gives back what it was given.
extension StyleContext on BuildContext {
  AppStyle get style => AppStyle.of(this);

  /// The six text sizes of the theme.
  TextSizes get text => TextSizes(style);

  /// [gap] pixels of the design.
  double space(double gap) => gap * style(SpaceProps.scale);

  /// [insets] of the design.
  EdgeInsets insets(EdgeInsets insets) {
    final k = style(SpaceProps.scale);
    return k == 1 ? insets : insets * k;
  }

  EdgeInsetsDirectional insetsDirectional(EdgeInsetsDirectional insets) {
    final k = style(SpaceProps.scale);
    return k == 1 ? insets : insets * k;
  }

  /// An icon [size] pixels large in the design.
  double iconSize(double size) => size * style(SizeProps.icons);

  /// The corner of a box that has one of [radius] in the design: the four
  /// steps of the theme, and what lies between them.
  double corner(double radius) => style.corner(radius);

  /// [corner] on all four sides.
  BorderRadius corners(double radius) => BorderRadius.circular(corner(radius));

  /// The corner of a picture in the frame of a message, 4 from its edge.
  double get framedPictureCorner =>
      (style(ShapeProps.bubble) - 4).clamp(0, 44).toDouble();

  /// Text as heavy as [weight] in the design: 700 is a title, 600 a name, 500
  /// a tab.
  FontWeight weight(int weight) => switch (weight) {
    >= 700 => fontWeight(style(TextProps.titleWeight) + weight - 700),
    600 => fontWeight(style(TextProps.strongWeight)),
    500 => fontWeight(style(TextProps.mediumWeight)),
    _ => FontWeight.values[weight ~/ 100 - 1],
  };

  /// A movement of [milliseconds] in the design; over at once for a person who
  /// asked the device for less movement. Never zero: a scroll view refuses to
  /// move in no time at all.
  Duration motion(int milliseconds) {
    final still = MediaQuery.maybeDisableAnimationsOf(this) ?? false;
    final length = still ? 0 : milliseconds * 1000 * style(MotionProps.scale);
    return Duration(microseconds: math.max(1, length.round()));
  }

  Curve get motionCurve => style(MotionProps.curve).curve;
}

extension StyleCorners on AppStyle {
  static const _steps = <(double, NumberProp)>[
    (12, ShapeProps.small),
    (16, ShapeProps.control),
    (20, ShapeProps.inner),
    (28, ShapeProps.card),
  ];

  /// See [StyleContext.corner].
  double corner(double radius) {
    if (radius <= 0) return 0;
    var (fromAt, from) = (0.0, 0.0);
    for (final (at, prop) in _steps) {
      final to = this(prop);
      if (radius <= at) {
        return from + (to - from) * (radius - fromAt) / (at - fromAt);
      }
      (fromAt, from) = (at, to);
    }
    // Rounder than a card is a pill or a circle: it follows the buttons.
    return this(ShapeProps.button) >= 99 || this(ShapeProps.card) >= 28
        ? radius
        : radius * this(ShapeProps.card) / ShapeProps.card.standard;
  }
}

/// The six sizes of text; see [TextProps].
@immutable
class TextSizes {
  const TextSizes(this._style);
  final AppStyle _style;

  double get title => _style(TextProps.title);
  double get heading => _style(TextProps.heading);
  double get lead => _style(TextProps.lead);
  double get body => _style(TextProps.body);
  double get label => _style(TextProps.label);
  double get small => _style(TextProps.small);
}

/// The weight nearest to a number of a theme.
FontWeight fontWeight(double value) =>
    FontWeight.values[(value / 100).round().clamp(1, 9) - 1];
