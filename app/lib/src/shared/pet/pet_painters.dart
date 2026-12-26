import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A "U": the left, right and bottom borders of a box with round bottom
/// corners, as the Expo client draws its smile.
class SmilePainter extends CustomPainter {
  const SmilePainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = math.min(size.width / 2, size.height);
    final center = Offset(size.width / 2, size.height - outer);
    final radius = outer - width / 2;
    final path = Path()
      ..moveTo(center.dx - radius, 0)
      ..lineTo(center.dx - radius, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(center.dx + radius, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(SmilePainter o) => o.color != color || o.width != width;
}

/// The headphone band: the top, left and right borders of a box whose top
/// corners are as round as half its width.
class ArchPainter extends CustomPainter {
  const ArchPainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final path = Path()
      ..moveTo(width / 2, size.height)
      ..lineTo(width / 2, r)
      ..arcTo(
        Rect.fromCircle(center: Offset(r, r), radius: r - width / 2),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(size.width - width / 2, size.height);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(ArchPainter o) => o.color != color || o.width != width;
}

/// A cone: apex at the top middle, base along the bottom (the "zero width box
/// with a coloured bottom border" of the Expo client).
class TrianglePainter extends CustomPainter {
  const TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(TrianglePainter o) => o.color != color;
}
