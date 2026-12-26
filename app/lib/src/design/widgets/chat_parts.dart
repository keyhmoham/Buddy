import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_shape.dart';
import '../tokens/design_palette.dart';
import 'surface_box.dart';

/// Sizes of a chat's page.
abstract final class ChatMetrics {
  /// The parts of the header, and the space over them and beside them.
  static const island = 52.0, islandTop = 10.0, side = 12.0;

  /// Between two parts of the header, and between it and the first message.
  static const gap = 8.0;

  /// The header with the space over it.
  static const header = islandTop + island;

  static const composerBottom = 16.0;
}

/// What a chat's messages lie on: a plain tone with a soft glow near the top
/// and another near the bottom.
class ChatWallPainter extends CustomPainter {
  const ChatWallPainter(this.palette, {this.glow = true});
  final DesignPalette palette;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = palette.wall);
    void glow(Color color, Offset at) {
      if (color.a == 0) return;
      // To the farthest corner, and gone a little past half way there.
      final reach = Offset(
        at.dx > size.width / 2 ? at.dx : size.width - at.dx,
        at.dy > size.height / 2 ? at.dy : size.height - at.dy,
      ).distance;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: at, radius: reach * .55)),
      );
    }

    if (!this.glow) return;
    glow(palette.wallFar, Offset(size.width * .1, size.height * .8));
    glow(palette.wallNear, Offset(size.width * .8, size.height * .1));
  }

  @override
  bool shouldRepaint(ChatWallPainter old) =>
      old.glow != glow ||
      old.palette.wall != palette.wall ||
      old.palette.wallNear != palette.wallNear ||
      old.palette.wallFar != palette.wallFar;
}

/// A part that floats over a chat: one of the header's, or the composer.
class ChatIsland extends StatelessWidget {
  const ChatIsland({
    super.key,
    required this.child,
    this.radius = AppShape.card,
    this.solid = false,
  });
  final Widget child;
  final double radius;

  /// Nothing of the messages shows through.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final style = context.style, p = style.palette;
    return SurfaceBox(
      color: solid
          ? p.card
          : p.island.withValues(
              alpha: p.island.a * style(SurfaceProps.barOpacity),
            ),
      shape: style.shape(
        math.min(radius, style(ShapeProps.bar)),
        side: style.line(ShapeProps.floatLine),
      ),
      shadows: style.shadow(SurfaceProps.barShadow, near: .5),
      child: child,
    );
  }
}

/// Lays its sliver against the end of the viewport while all of it fits, so a
/// short conversation sits just above the message bar.
class SliverRestAtEnd extends SingleChildRenderObjectWidget {
  const SliverRestAtEnd({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverRestAtEnd();
}

class _RenderSliverRestAtEnd extends RenderProxySliver {
  double _shift = 0;

  @override
  void performLayout() {
    super.performLayout();
    final inner = geometry!;
    _shift = 0;
    if (inner.scrollOffsetCorrection != null) return;
    final room =
        constraints.viewportMainAxisExtent - constraints.precedingScrollExtent;
    if (inner.scrollExtent >= room || constraints.scrollOffset > 0) return;
    _shift = room - inner.scrollExtent;
    final extent = math.min(room, constraints.remainingPaintExtent);
    geometry = SliverGeometry(
      scrollExtent: room,
      paintExtent: extent,
      layoutExtent: extent,
      maxPaintExtent: math.max(room, inner.maxPaintExtent),
      hitTestExtent: extent,
      cacheExtent: math.max(extent, inner.cacheExtent),
      hasVisualOverflow: inner.hasVisualOverflow,
    );
  }

  @override
  double childMainAxisPosition(RenderSliver child) => _shift;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, _shift, 0, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null && child!.geometry!.visible) {
      context.paintChild(child!, offset + Offset(0, _shift));
    }
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      child != null &&
      child!.geometry!.hitTestExtent > 0 &&
      child!.hitTest(
        result,
        mainAxisPosition: mainAxisPosition - _shift,
        crossAxisPosition: crossAxisPosition,
      );
}
