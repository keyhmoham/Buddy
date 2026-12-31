import 'dart:ui';

import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';

/// A box of the theme: its fill, its edge and shadow, the answer to a press,
/// and glass where the theme has it.
///
/// Every card, bar, sheet and floating button is one of these, so what a theme
/// says about surfaces holds for all of them.
class SurfaceBox extends StatelessWidget {
  const SurfaceBox({
    super.key,
    required this.color,
    required this.shape,
    required this.child,
    this.shadows = const [],
    this.onTap,
    this.accent,
    this.blurs = true,
    this.gradient,
  });

  /// The fill. One that can be seen through is glass.
  final Color color;
  final ShapeBorder shape;
  final List<BoxShadow> shadows;
  final Widget child;
  final VoidCallback? onTap;

  /// The colour of a press.
  final Color? accent;

  /// Whether something can move behind it. A box in the middle of a page has
  /// nothing but the page behind it: blurring that costs a layer for each box
  /// and changes nothing.
  final bool blurs;

  /// Over [color], for a card that stands out.
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final glass = color.a > 0 && color.a < 1;
    final sigma = glass && blurs ? style(SurfaceProps.blur) : 0.0;
    final sheen = glass ? style(SurfaceProps.sheen) : 0.0;
    Widget inside = onTap == null
        ? child
        : InkWell(
            onTap: onTap,
            customBorder: shape,
            splashFactory: ThemeChrome.splashFactory(context),
            highlightColor: ThemeChrome.pressHighlight(context, accent: accent),
            splashColor: ThemeChrome.pressSplash(context, accent: accent),
            child: child,
          );
    if (gradient != null) {
      inside = Ink(
        decoration: ShapeDecoration(shape: shape, gradient: gradient),
        child: inside,
      );
    }
    Widget box = Material(
      color: color,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: inside,
    );
    if (sheen > 0) {
      box = CustomPaint(
        foregroundPainter: _Sheen(shape, Directionality.maybeOf(context), sheen * (style.dark ? .5 : 1)),
        child: box,
      );
    }
    if (sigma > 0) {
      box = ClipPath(
        clipper: ShapeBorderClipper(shape: shape, textDirection: Directionality.maybeOf(context)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: RepaintBoundary(child: box),
        ),
      );
    }
    if (shadows.isEmpty) return box;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: [
          for (final s in shadows)
            // Never under the see-through fill itself.
            glass ? s.copyWith(blurStyle: BlurStyle.outer) : s,
        ],
      ),
      child: box,
    );
  }
}

/// Light on the edge of glass: strong at the upper left, faint across.
class _Sheen extends CustomPainter {
  const _Sheen(this.shape, this.direction, this.strength);
  final ShapeBorder shape;
  final TextDirection? direction;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawPath(
      shape.getOuterPath(rect.deflate(.5), textDirection: direction),
      Paint()
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: strength),
            Colors.white.withValues(alpha: strength * .1),
            Colors.white.withValues(alpha: strength * .4),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Sheen old) => old.shape != shape || old.direction != direction || old.strength != strength;
}

/// A box with a line down its leading side: a quote, a note, a card's mark.
///
/// Flutter paints a line on one side only together with rounded corners, or
/// with none at all, never with corners of zero: a square theme gets none.
BoxDecoration sideLineBox({
  required Color? line,
  Color? fill,
  double width = 3,
  BorderRadius? corners,
  List<BoxShadow>? shadow,
}) => BoxDecoration(
  color: fill,
  borderRadius: corners == BorderRadius.zero ? null : corners,
  border: line == null
      ? null
      : BorderDirectional(
          start: BorderSide(color: line, width: width),
        ),
  boxShadow: shadow,
);
