import 'package:flutter/material.dart';

class EdgeBumpPainter extends CustomPainter {
  const EdgeBumpPainter({
    required this.fill,
    required this.shadow,
    this.mirror = false,
  });
  final Color fill;
  final Color shadow;

  /// Drawn for the right edge of the screen; [mirror] flips it for the left
  /// edge, where the end of the screen is in a right-to-left language.
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    var path = Path()
      ..moveTo(w, 0)
      ..cubicTo(w, h * .3, 0, h * .3, 0, h / 2)
      ..cubicTo(0, h * .7, w, h * .7, w, h)
      ..close();
    if (mirror) {
      // x → w − x
      path = path.transform(
        (Matrix4.identity()
              ..translateByDouble(w, 0, 0, 1)
              ..scaleByDouble(-1, 1, 1, 1))
            .storage,
      );
    }
    canvas.drawShadow(path, shadow.withValues(alpha: .5), 3, false);
    canvas.drawPath(path, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(covariant EdgeBumpPainter old) =>
      old.fill != fill || old.shadow != shadow || old.mirror != mirror;
}
