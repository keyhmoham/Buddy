import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/design_palette.dart';
import '../glass_surface.dart';

/// Sizes of a chat's page.
abstract final class ChatMetrics {
  /// The messages of a wide pane are at most this wide.
  static const double column = 640;

  /// The parts of the header, and the space over them and beside them.
  static const island = 52.0, islandTop = 10.0, side = 12.0;

  /// Between two parts of the header, and between it and the first message.
  static const gap = 8.0;

  /// The header with the space over it.
  static const header = islandTop + island;

  static const composer = 56.0, composerBottom = 16.0;

  /// Between two messages.
  static const messageGap = 6.0;
}

/// What a chat's messages lie on: a plain tone with a soft glow near the top
/// and another near the bottom.
class ChatWallPainter extends CustomPainter {
  const ChatWallPainter(this.palette);
  final DesignPalette palette;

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

    glow(palette.wallFar, Offset(size.width * .1, size.height * .8));
    glow(palette.wallNear, Offset(size.width * .8, size.height * .1));
  }

  @override
  bool shouldRepaint(ChatWallPainter old) =>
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
    final corners = BorderRadius.circular(radius);
    if (!context.flatDesign) {
      return GlassSurface(
        alpha: AppSurfaces.cardAlphaOf(context) * .95,
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: corners,
        child: child,
      );
    }
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          if (!dark)
            const BoxShadow(
              color: Color(0x141D3C39),
              blurRadius: 12,
              offset: Offset(0, 3),
              // Never under the see-through fill itself.
              blurStyle: BlurStyle.outer,
            ),
        ],
      ),
      child: Material(
        color: solid ? p.card : p.island,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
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
