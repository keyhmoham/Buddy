import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The colours of the logo. It is a picture: it looks the same in every theme.
abstract final class TootiColors {
  static const tile = [Color(0xFFEAF4FE), Color(0xFFCFE4FA)];

  /// Behind the bird where it fills a part of a page, light and dark.
  static const sky = [Color(0xFF2B7DE0), Color(0xFF0E4377)];
  static const night = [Color(0xFF17406B), Color(0xFF0B1A2B)];
}

/// How the bird holds itself; all from 0 to 1, but [look], which is where its eye goes (-1 to 1 each way).
@immutable
class BirdPose {
  const BirdPose({this.lid = 0, this.wing = 0, this.beak = 0, this.look = Offset.zero});

  /// The eye is shut.
  final double lid;

  /// The wing is in front of the eye.
  final double wing;

  /// The beak is open.
  final double beak;
  final Offset look;

  @override
  bool operator ==(Object other) =>
      other is BirdPose && other.lid == lid && other.wing == wing && other.beak == beak && other.look == look;

  @override
  int get hashCode => Object.hash(lid, wing, beak, look);
}

/// The bird's feathers. The logo has its own; the assistant wears the theme's accent.
@immutable
class BirdColours {
  const BirdColours({
    this.feather = const [Color(0xFF3F93F5), Color(0xFF1857C8)],
    this.tail = const [Color(0xFF1F6FE0), Color(0xFF16B9C4)],
    this.belly = const [Color(0xFFFFD84A), Color(0xFFF6AD1B)],
    this.wing = const [Color(0xFF1F7DE8), Color(0xFF1498D6), Color(0xFF16B9C4)],
    this.crown = const Color(0xFF3FBF6A),
    this.wrinkles = const Color(0x591857C8),
  });

  /// One hue only, all of it from [accent].
  factory BirdColours.accent(Color accent) {
    Color lighter(double t) => Color.lerp(accent, Colors.white, t)!;
    final deep = Color.lerp(accent, Colors.black, .26)!;
    return BirdColours(
      feather: [lighter(.14), accent],
      tail: [deep, deep],
      belly: [lighter(.76), lighter(.66)],
      wing: [deep, deep, deep],
      crown: const Color(0x00000000),
      wrinkles: const Color(0x00000000),
    );
  }

  final List<Color> feather, tail, belly, wing;

  /// The patch over its beak, and the lines under its eye.
  final Color crown, wrinkles;

  @override
  bool operator ==(Object other) =>
      other is BirdColours &&
      listEquals(other.feather, feather) &&
      listEquals(other.tail, tail) &&
      listEquals(other.belly, belly) &&
      listEquals(other.wing, wing) &&
      other.crown == crown &&
      other.wrinkles == wrinkles;

  @override
  int get hashCode => Object.hash(Object.hashAll(feather), Object.hashAll(belly), crown);
}

/// Tooti's parrot, from the same lines as assets/brand/tooti_icon.svg (tool/logo/render.js): a square picture whose
/// tail hangs out below it.
class BirdPainter extends CustomPainter {
  const BirdPainter({this.pose = const BirdPose(), this.flip = false, this.colours = const BirdColours()});

  final BirdColours colours;

  final BirdPose pose;

  /// It looks to the left.
  final bool flip;

  static const box = 512.0;

  static final _tail = Path()
    ..moveTo(130, 400)
    ..cubicTo(104, 450, 92, 510, 80, 580)
    ..lineTo(196, 540)
    ..cubicTo(214, 490, 212, 440, 196, 396)
    ..close();
  static final _crest = Path()
    ..moveTo(214, 124)
    ..cubicTo(176, 96, 126, 84, 74, 100)
    ..cubicTo(112, 108, 140, 126, 154, 150)
    ..close();
  static final _bodyOval = Rect.fromCenter(center: const Offset(226, 360), width: 280, height: 244);
  static final _headCircle = Rect.fromCircle(center: const Offset(250, 228), radius: 134);
  static final _shape = Path()
    ..addOval(_bodyOval)
    ..addOval(_headCircle);
  static final _wing = Path()
    ..moveTo(150, 318)
    ..cubicTo(214, 296, 304, 336, 296, 408)
    ..cubicTo(238, 444, 162, 408, 140, 350)
    ..close();
  static final _feathers = Path()
    ..moveTo(172, 356)
    ..cubicTo(214, 344, 258, 364, 268, 396)
    ..moveTo(178, 380)
    ..cubicTo(212, 372, 244, 384, 256, 406);
  static final _wrinkles = Path()
    ..moveTo(262, 226)
    ..relativeCubicTo(14, 8, 30, 10, 46, 6)
    ..moveTo(266, 240)
    ..relativeCubicTo(14, 8, 28, 8, 42, 2);
  static final _beakTop = Path()
    ..moveTo(330, 156)
    ..cubicTo(410, 142, 468, 196, 454, 266)
    ..cubicTo(448, 296, 424, 314, 396, 306)
    ..cubicTo(402, 286, 392, 268, 368, 262)
    ..cubicTo(346, 256, 332, 248, 326, 238)
    ..close();
  static final _beakShine = Path()
    ..moveTo(330, 156)
    ..cubicTo(380, 150, 424, 170, 440, 204)
    ..cubicTo(410, 186, 366, 184, 330, 196)
    ..close();
  static final _beakLow = Path()
    ..moveTo(330, 262)
    ..cubicTo(362, 262, 392, 272, 396, 298)
    ..cubicTo(370, 304, 344, 292, 332, 274)
    ..close();
  static final _shutEye = Path()
    ..moveTo(278, 206)
    ..cubicTo(286, 217, 306, 217, 314, 206);

  /// A fill that runs over [box] from one corner to the other, or from the top down.
  static Paint _fill(Rect box, List<Color> colors, {List<double>? stops, bool down = false}) => Paint()
    ..isAntiAlias = true
    ..shader = LinearGradient(
      begin: down ? Alignment.topCenter : Alignment.topLeft,
      end: down ? Alignment.bottomCenter : Alignment.bottomRight,
      colors: colors,
      stops: stops,
    ).createShader(box);

  static final _beakFill = _fill(_beakTop.getBounds(), const [Color(0xFF4A5568), Color(0xFF262D3A)]);

  static Paint _line(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = color;

  static Paint _flat(Color color) => Paint()..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = _fill(const Rect.fromLTRB(0, 250, 512, 480), colours.belly, down: true);
    canvas.save();
    if (flip) canvas.transform((Matrix4.translationValues(size.width, 0, 0)..scaleByDouble(-1, 1, 1, 1)).storage);
    canvas
      ..scale(size.shortestSide / box)
      ..translate(10, 14)
      ..drawPath(_tail, _fill(_tail.getBounds(), colours.tail, down: true))
      ..drawPath(_crest, _fill(_crest.getBounds(), colours.feather))
      ..drawOval(_bodyOval, _fill(_bodyOval, colours.feather))
      ..drawOval(_headCircle, _fill(_headCircle, colours.feather))
      ..save()
      ..clipPath(_shape)
      ..drawOval(const Rect.fromLTRB(222, 232, 414, 512), gold)
      ..drawOval(const Rect.fromLTRB(258, 254, 378, 346), gold)
      ..drawOval(const Rect.fromLTRB(252, 58, 392, 134), _flat(colours.crown))
      ..restore();
    if (pose.wing == 0) _paintWing(canvas);

    canvas
      ..drawOval(const Rect.fromLTRB(244, 167, 344, 257), _flat(Colors.white))
      ..drawPath(_wrinkles, _line(colours.wrinkles, 4));

    // The lower half of the beak turns where the two meet.
    canvas
      ..save()
      ..translate(332, 262)
      ..rotate(.42 * pose.beak)
      ..translate(-332, -262)
      ..drawPath(_beakLow, _flat(const Color(0xFF1C222D)))
      ..restore()
      ..drawPath(_beakTop, _beakFill)
      ..drawPath(_beakShine, _flat(const Color(0x38FFFFFF)))
      ..drawOval(const Rect.fromLTRB(248, 237, 288, 259), _flat(const Color(0xBFFF9A92)));

    if (pose.lid > .85) {
      canvas.drawPath(_shutEye, _line(const Color(0xFF0E2A47), 8));
    } else {
      final open = 1 - pose.lid;
      final eye = Offset(296 + 9 * pose.look.dx, 204 + 9 * pose.look.dy);
      canvas
        ..save()
        ..translate(eye.dx, eye.dy)
        ..scale(1, open)
        ..drawCircle(Offset.zero, 17, _flat(const Color(0xFF0E2A47)))
        ..drawCircle(const Offset(6, -6), 6, _flat(Colors.white))
        ..restore();
    }
    if (pose.wing > 0) _paintWing(canvas);
    canvas.restore();
  }

  /// The wing, lifted from its shoulder until it is in front of the eye.
  void _paintWing(Canvas canvas) {
    canvas
      ..save()
      ..translate(150, 340)
      ..rotate(-1.16 * pose.wing)
      ..scale(1 + .42 * pose.wing)
      ..translate(-150, -340)
      ..drawPath(_wing, _fill(_wing.getBounds(), colours.wing, stops: const [0, .6, 1]))
      ..drawPath(_feathers, _line(const Color(0x59FFFFFF), 6))
      ..restore();
  }

  @override
  bool shouldRepaint(BirdPainter old) => old.pose != pose || old.flip != flip || old.colours != colours;
}

/// The bird standing in its light disc, as on the launch screens (tool/logo/render.js, inDisc).
class BirdOnDisc extends StatelessWidget {
  const BirdOnDisc({super.key, required this.size, this.pose = const BirdPose(), this.flip = false, this.rings});

  final double size;
  final BirdPose pose;
  final bool flip;

  /// The colour of two faint rings around the disc; none when null.
  final Color? rings;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _DiscPainter(rings),
    foregroundPainter: _BirdInDisc(pose: pose, flip: flip),
  );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.rings);
  final Color? rings;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), r = size.shortestSide / 2;
    if (rings case final color?) {
      canvas
        ..drawCircle(center, r * 1.32, Paint()..color = color.withValues(alpha: color.a * .5))
        ..drawCircle(center, r * 1.15, Paint()..color = color);
    }
    canvas.drawCircle(
      center,
      r,
      Paint()..shader = ui.Gradient.linear(center - Offset(r, r) * .7, center + Offset(r, r) * .7, TootiColors.tile),
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) => old.rings != rings;
}

class _BirdInDisc extends CustomPainter {
  const _BirdInDisc({required this.pose, required this.flip});
  final BirdPose pose;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas
      ..save()
      ..clipPath(Path()..addOval(Offset.zero & size))
      ..translate(side * -.08, 0);
    BirdPainter(pose: pose, flip: flip).paint(canvas, Size.square(side * 1.08));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BirdInDisc old) => old.pose != pose || old.flip != flip;
}
