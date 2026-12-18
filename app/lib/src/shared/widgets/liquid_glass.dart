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
  });

  final ShapeBorder shape;
  final Widget child;

  /// Modal chrome: denser fill so text stays legible over busy backdrops.
  final bool thick;

  /// Backdrop blur + saturation lift (floating surfaces only).
  final bool blur;

  /// Optional colour laid over the fill (an accent wash, a state tint).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final style = LiquidGlassStyle.of(context, thick: thick);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    Widget glass = CustomPaint(
      painter: _GlassPainter(shape, direction, style, tint),
      foregroundPainter: _RimPainter(shape, direction, style),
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
  const _GlassPainter(this.shape, this.direction, this.style, this.tint);
  final ShapeBorder shape;
  final TextDirection direction;
  final LiquidGlassStyle style;
  final Color? tint;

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
          colors: [style.top, style.bottom],
        ).createShader(rect),
    );
    if (tint != null) canvas.drawPath(path, Paint()..color = tint!);
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.shape != shape ||
      old.direction != direction ||
      old.tint != tint ||
      old.style.top != style.top ||
      old.style.bottom != style.bottom;
}

class _RimPainter extends CustomPainter {
  const _RimPainter(this.shape, this.direction, this.style);
  final ShapeBorder shape;
  final TextDirection direction;
  final LiquidGlassStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 4) return;
    final rect = Offset.zero & size;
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
          colors: [style.rim, style.rim.withValues(alpha: 0), style.glint],
          stops: const [0, .5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.shape != shape ||
      old.direction != direction ||
      old.style.rim != style.rim ||
      old.style.glint != style.glint;
}
