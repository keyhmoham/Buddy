import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/liquid_glass_style.dart';

/// Liquid-glass material for a surface of any [shape].
///
/// Paints, behind [child]: a translucent fill that is denser at the top, and
/// over it a 1px specular rim that catches light on the upper-left edge and
/// glints faintly on the opposite one. Both are static, one path each, so a
/// list of them costs no extra layers.
///
/// Set [blur] only for surfaces that float above moving content (app bars,
/// tab pills, sheets, panels): it adds a backdrop blur with a saturation
/// lift, which is a saved layer plus a filter pass every frame. Cards that
/// scroll with the page sit on the plain page, so blurring changes nothing
/// there — leave [blur] off and they stay cheap.
///
/// The caller owns clipping and ink: put a transparent `Material` (with the
/// same [shape] and `clipBehavior`) inside. Callers fall back to their solid
/// surface when `LiquidGlassStyle.enabled` is false (non-glass packs, high
/// contrast).
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.shape,
    required this.child,
    this.thick = false,
    this.blur = false,
    this.tint,
    this.accent,
    this.fill = true,
    this.sheenExtent,
  });

  final ShapeBorder shape;
  final Widget child;

  /// Modal chrome: denser fill so text stays legible over busy backdrops.
  final bool thick;

  /// Backdrop blur + saturation lift (floating surfaces only).
  final bool blur;

  /// Optional colour laid over the fill (an accent wash, a state tint).
  final Color? tint;

  /// Accent glass for filled controls: the fill is this colour (translucent)
  /// instead of white / surface, with a sheen over the top half.
  final AccentGlass? accent;

  /// Paint the fill. Turn off when a Material underneath already paints it
  /// (buttons, FABs: so ink splashes stay visible) and only the sheen and
  /// rim should go on top.
  final bool fill;

  /// Lay the fill and rim gradients over at most this height from the top,
  /// for surfaces much taller than the screen. Null: over the whole surface.
  final double? sheenExtent;

  @override
  Widget build(BuildContext context) {
    final style = LiquidGlassStyle.of(context, thick: thick);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    Widget glass = CustomPaint(
      painter: fill
          ? _GlassPainter(shape, direction, style, tint, accent, sheenExtent)
          : null,
      foregroundPainter: _RimPainter(
        shape,
        direction,
        style,
        accent,
        sheenHere: !fill,
        sheenExtent: sheenExtent,
      ),
      child: child,
    );
    if (blur && style.sigma > 0) {
      glass = ClipPath(
        clipper: ShapeBorderClipper(shape: shape, textDirection: direction),
        child: BackdropFilter(
          filter: style.backdropFilter,
          child: RepaintBoundary(child: glass),
        ),
      );
    }
    return glass;
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter(
    this.shape,
    this.direction,
    this.style,
    this.tint,
    this.accent,
    this.sheenExtent,
  );
  final double? sheenExtent;
  final ShapeBorder shape;
  final TextDirection direction;
  final LiquidGlassStyle style;
  final Color? tint;
  final AccentGlass? accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = shape.getOuterPath(rect, textDirection: direction);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accent?.top ?? style.top, accent?.bottom ?? style.bottom],
        ).createShader(_lit(size, sheenExtent)),
    );
    if (tint != null) canvas.drawPath(path, Paint()..color = tint!);
    if (accent != null) _sheen(canvas, path, rect, accent!.sheen);
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.shape != shape ||
      old.direction != direction ||
      old.tint != tint ||
      old.accent != accent ||
      old.sheenExtent != sheenExtent ||
      old.style.top != style.top ||
      old.style.bottom != style.bottom;
}

/// The area a surface's gradients are laid over; past it they hold their last
/// colour.
Rect _lit(Size size, double? extent) => Offset.zero &
    Size(size.width,
        extent == null ? size.height : math.min(extent, size.height));

/// Light pooling along the top of an accent-glass surface: strongest at the
/// top edge, gone by the middle.
void _sheen(Canvas canvas, Path path, Rect rect, Color color) {
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0, .35],
      ).createShader(rect),
  );
}

class _RimPainter extends CustomPainter {
  const _RimPainter(
    this.shape,
    this.direction,
    this.style,
    this.accent, {
    required this.sheenHere,
    this.sheenExtent,
  });
  final double? sheenExtent;
  final ShapeBorder shape;
  final TextDirection direction;
  final LiquidGlassStyle style;
  final AccentGlass? accent;

  /// The fill is painted elsewhere, so the sheen goes on with the rim.
  final bool sheenHere;

  @override
  void paint(Canvas canvas, Size size) {
    paintGlassRim(canvas, size, shape, direction, style, accent,
        sheen: sheenHere, sheenExtent: sheenExtent);
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.shape != shape ||
      old.accent != accent ||
      old.sheenHere != sheenHere ||
      old.sheenExtent != sheenExtent ||
      old.direction != direction ||
      old.style.rim != style.rim ||
      old.style.glint != style.glint;
}

/// Paints the glass sheen (optional) and the 1px specular rim for a surface
/// of [size] shaped by [shape].
void paintGlassRim(
  Canvas canvas,
  Size size,
  ShapeBorder shape,
  TextDirection direction,
  LiquidGlassStyle style,
  AccentGlass? accent, {
  required bool sheen,
  double? sheenExtent,
}) {
  if (size.shortestSide < 4) return;
  final rect = Offset.zero & size;
  // With the fill painted elsewhere (buttons, FABs) the sheen still has
  // to land above it.
  if (accent != null && sheen) {
    _sheen(canvas, shape.getOuterPath(rect, textDirection: direction), rect,
        accent.sheen);
  }
  // Half a pixel in, so the 1px stroke lies fully inside the surface.
  final path = shape.getOuterPath(rect.deflate(.5), textDirection: direction);
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accent?.rim ?? style.rim,
          (accent?.rim ?? style.rim).withValues(alpha: 0),
          style.glint,
        ],
        stops: const [0, .5, 1],
      ).createShader(_lit(size, sheenExtent)),
  );
}

/// A button/FAB outline that paints the liquid-glass sheen and rim as the
/// shape's own border.
///
/// `ButtonStyle.foregroundBuilder` only wraps the label, inside the button's
/// padding, so glass drawn there covers the text box instead of the button.
/// Material paints a shape's border over the whole surface, so doing it here
/// covers the full size, corners and radius, with ripples still beneath.
class GlassButtonBorder extends OutlinedBorder {
  const GlassButtonBorder({
    required this.inner,
    required this.style,
    required this.accent,
  }) : super(side: BorderSide.none);

  final OutlinedBorder inner;
  final LiquidGlassStyle style;
  final AccentGlass accent;

  @override
  EdgeInsetsGeometry get dimensions => inner.dimensions;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      inner.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      inner.getOuterPath(rect, textDirection: textDirection);

  @override
  OutlinedBorder copyWith({BorderSide? side}) => GlassButtonBorder(
        inner: inner.copyWith(side: side),
        style: style,
        accent: accent,
      );

  @override
  ShapeBorder scale(double t) => GlassButtonBorder(
        inner: inner.scale(t) as OutlinedBorder,
        style: style,
        accent: accent,
      );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    // The pack's own outline (if any) first, then the glass on top.
    inner.paint(canvas, rect, textDirection: textDirection);
    canvas.save();
    canvas.translate(rect.left, rect.top);
    paintGlassRim(
      canvas,
      rect.size,
      inner,
      textDirection ?? TextDirection.ltr,
      style,
      accent,
      sheen: true,
    );
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is GlassButtonBorder &&
      other.inner == inner &&
      other.style.rim == style.rim &&
      other.style.glint == style.glint &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(inner, style.rim, style.glint, accent);
}
