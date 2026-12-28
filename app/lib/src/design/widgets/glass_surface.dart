import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_shape.dart';
import '../tokens/theme_surface.dart';
import 'surface_box.dart';

/// A surface by what it is for: a card on a page, or, as an [overlay], a page
/// of its own over the others (a sheet, a dialog, a panel).
///
/// When it is the body of something shown inside `showAppSheet`, pass
/// [embedded]: the sheet has the fill then, and this stays clear.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.onTap,
    this.color,
    this.overlay = false,
    this.border = true,
    this.embedded = false,
  });

  final Widget child;

  /// The corners of the design; the theme's own card corners when null.
  /// [BorderRadius.zero] is a surface from edge to edge, a pill stays one.
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  /// The fill instead of the surface's own.
  final Color? color;
  final bool overlay;

  /// Whether the theme may draw a line around it.
  final bool border;

  /// Clear, because what holds it is a surface already.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    if (embedded && onTap == null) return child;
    final style = context.style, p = style.palette;
    final fill = overlay
        ? p.page.withValues(alpha: style(SurfaceProps.overlayOpacity))
        : ThemeSurface.colorIn(style, SurfaceRole.card);
    return SurfaceBox(
      color: embedded ? Colors.transparent : color ?? fill,
      shape: style.shapeOf(
        _corners(context),
        side: !border || embedded ? BorderSide.none : style.line(overlay ? ShapeProps.floatLine : ShapeProps.cardLine),
      ),
      shadows: overlay || embedded || borderRadius == BorderRadius.zero
          ? const []
          : style.shadow(SurfaceProps.cardShadow),
      onTap: onTap,
      blurs: overlay || Scrollable.maybeOf(context) == null,
      child: OnCard(!overlay, child: child),
    );
  }

  BorderRadius _corners(BuildContext context) {
    final asked = borderRadius;
    if (asked == null) return ThemeChrome.cardCorners(context);
    final r = asked.topLeft.x;
    final even = r == asked.topRight.x && r == asked.bottomLeft.x && r == asked.bottomRight.x;
    if (!even || r == 0 || overlay) return asked;
    // A pill or a circle has the ends of the theme's bars.
    return r > AppShape.card
        ? BorderRadius.circular(math.min(r, context.style(ShapeProps.bar)))
        : ThemeChrome.cardCorners(context);
  }
}

/// Whether something stands on a card, or on a page or sheet: a field takes the
/// fill that can be seen there.
class OnCard extends InheritedWidget {
  const OnCard(this.card, {super.key, required super.child});
  final bool card;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OnCard>()?.card ?? false;

  @override
  bool updateShouldNotify(OnCard old) => old.card != card;
}

/// A [Card] in the look of the app's surfaces.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.margin = EdgeInsets.zero, this.color, this.embedded = false});

  final Widget child;
  final EdgeInsetsGeometry margin;
  final Color? color;

  /// See [GlassSurface.embedded].
  final bool embedded;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: GlassSurface(color: color, embedded: embedded, child: child),
  );
}

/// The surface of a [Drawer] or a side rail. The drawer around it has to be
/// clear.
class GlassDrawerSurface extends StatelessWidget {
  const GlassDrawerSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(AppShape.innerOf(context));
    return GlassSurface(
      overlay: true,
      borderRadius: BorderRadiusDirectional.horizontal(end: r).resolve(Directionality.of(context)),
      border: false,
      child: child,
    );
  }
}
