import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pet_look.dart';

/// Tooti's parrots. An agent's creature is drawn here from its [PetLook], in a
/// 100 unit box, facing right: the colour is the plumage, the topper the crest,
/// the pattern a marking. The assistant is not one of these: it is the logo's
/// own bird (`BirdPainter`) in the theme's accent.
///
/// The web client draws the same lines (`frontend/src/ui/pet/parrot.ts`).

@immutable
class Plumage {
  const Plumage(
    this.body,
    this.wing,
    this.belly,
    this.patch,
    this.crest,
    this.beak,
    this.low,
    this.tail,
    this.cheek,
    this.beakScale,
  );

  final Color body, wing, belly, patch, crest, beak, low, tail;

  /// The colour of the cheek patch.
  final Color cheek;

  /// How big its beak is: a budgie's is small, a macaw's large.
  final double beakScale;
}

const _plumage = <String, Plumage>{
  'mint': Plumage(
    Color(0xFF1F9D63),
    Color(0xFF12754A),
    Color(0xFFBFE66B),
    Color(0xFFFFD83D),
    Color(0xFFFFD83D),
    Color(0xFFF3C56B),
    Color(0xFFC98F3C),
    Color(0xFFE4572E),
    Color(0xFF2FD0E0),
    .95,
  ),
  'sky': Plumage(
    Color(0xFF2AA7D8),
    Color(0xFF1B769F),
    Color(0xFFD9F3FF),
    Color(0xFFFFE45C),
    Color(0xFFFFE45C),
    Color(0xFFF5A623),
    Color(0xFFC9800F),
    Color(0xFF245FB0),
    Color(0xFF5B4FD0),
    .74,
  ),
  'grape': Plumage(
    Color(0xFF7A55D1),
    Color(0xFF2E9E6B),
    Color(0xFFFFAB40),
    Color(0xFF4A3AA8),
    Color(0xFF9D7FF0),
    Color(0xFFFF7A2F),
    Color(0xFFD2561A),
    Color(0xFF2E9E6B),
    Color(0xFF35D0C0),
    .86,
  ),
  'berry': Plumage(
    Color(0xFFD9529A),
    Color(0xFF8F93A8),
    Color(0xFFF59AC6),
    Color(0xFFFFD9EA),
    Color(0xFFFFCFE4),
    Color(0xFFF4E8D0),
    Color(0xFFCBBB99),
    Color(0xFF8F93A8),
    Color(0xFF9C1F66),
    .82,
  ),
  'sunset': Plumage(
    Color(0xFFE2492F),
    Color(0xFF2F6FD0),
    Color(0xFFFFC93C),
    Color(0xFFFFF6EE),
    Color(0xFFFF7A45),
    Color(0xFFF1E4CC),
    Color(0xFF2B2C34),
    Color(0xFF2F6FD0),
    Color(0xFF2F6FD0),
    1.12,
  ),
  'honey': Plumage(
    Color(0xFFF4B41A),
    Color(0xFF2F9A58),
    Color(0xFFF4722B),
    Color(0xFFFF8A2A),
    Color(0xFFFFDD55),
    Color(0xFF4A4652),
    Color(0xFF2B2931),
    Color(0xFF2F9A58),
    Color(0xFFE2492F),
    .88,
  ),
  'ocean': Plumage(
    Color(0xFF2F5FC4),
    Color(0xFF1796C8),
    Color(0xFFFFC533),
    Color(0xFFFFFFFF),
    Color(0xFF3FBF6A),
    Color(0xFF39414F),
    Color(0xFF1C222D),
    Color(0xFF1796C8),
    Color(0xFF1C222D),
    1.1,
  ),
  'slate': Plumage(
    Color(0xFF718196),
    Color(0xFF4D5C6E),
    Color(0xFFC3CCD8),
    Color(0xFFF4F5F7),
    Color(0xFF97A6B8),
    Color(0xFF2A2E37),
    Color(0xFF15181E),
    Color(0xFFD93A32),
    Color(0xFFD93A32),
    .96,
  ),
};

Plumage plumageOf(String colour) => _plumage[colour] ?? _plumage['mint']!;

const _ink = Color(0xFF10243F);

/// The part of the 100 unit box that is shown: all of the bird, or, where it is
/// small, the head.
Rect parrotWindow({required bool small}) =>
    small ? const Rect.fromLTWH(20, 4, 80, 80) : const Rect.fromLTWH(-4, -6, 108, 108);

/// Cuts a bird that stands in no disc round below, so that it has no flat cut.
Path parrotCut(Rect window) => Path.combine(
  PathOperation.union,
  Path()..addOval(window),
  Path()..addRect(Rect.fromLTRB(window.left - 20, window.top - 20, window.right + 20, window.center.dy)),
);

final _paths = <String, Path>{};

/// A path from SVG path data: only absolute `M L C Q Z`, which is all that is
/// used here, so the lines stay the ones the design was approved with.
Path _d(String data) => _paths.putIfAbsent(data, () {
  final path = Path();
  for (final m in RegExp('([MLCQZ])([^MLCQZ]*)').allMatches(data)) {
    final n = [for (final x in RegExp(r'-?\d*\.?\d+').allMatches(m[2]!)) double.parse(x[0]!)];
    switch (m[1]) {
      case 'M':
        path.moveTo(n[0], n[1]);
      case 'L':
        path.lineTo(n[0], n[1]);
      case 'C':
        for (var i = 0; i + 5 < n.length; i += 6) {
          path.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5]);
        }
      case 'Q':
        path.quadraticBezierTo(n[0], n[1], n[2], n[3]);
      case 'Z':
        path.close();
    }
  }
  return path;
});

Paint _fill(Color color) => Paint()..color = color;

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = color;

void _oval(Canvas c, double x, double y, double rx, double ry, Color color) =>
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2), _fill(color));

void _turn(Canvas c, double x, double y, double degrees) => c
  ..translate(x, y)
  ..rotate(degrees * math.pi / 180)
  ..translate(-x, -y);

/// One agent's parrot, in one moment of how it feels.
class ParrotPainter extends CustomPainter {
  const ParrotPainter({
    required this.look,
    this.head = 0,
    this.crest = 0,
    this.eyeOpen = 1,
    this.happy = false,
    this.asleep = false,
    this.glance = Offset.zero,
    this.beak = 0,
    this.wing = 0,
    this.small = false,
    this.framed = false,
  });

  final PetLook look;

  /// How far the head is tilted, and the crest swayed, in degrees.
  final double head, crest;

  /// 1 open, near 0 mid blink.
  final double eyeOpen;
  final bool happy, asleep;

  /// Where the pupil is from the middle of the eye.
  final Offset glance;

  /// How far the beak is open, 0 to 1.
  final double beak;

  /// How the raised wing flaps, in degrees (when [happy]).
  final double wing;

  /// Only the head is shown.
  final bool small;

  /// A disc around it cuts it; without one it rounds itself off.
  final bool framed;

  @override
  void paint(Canvas canvas, Size size) {
    final window = parrotWindow(small: small);
    final p = plumageOf(look.color);
    final hat = const {'cap', 'santa', 'witch', 'party'}.contains(look.accessory);
    canvas
      ..save()
      ..scale(size.shortestSide / window.width)
      ..translate(-window.left, -window.top);
    if (!framed) canvas.clipPath(parrotCut(window));

    canvas.drawPath(_d('M22 70C10 82 6 98 4 112L26 108C31 96 32 86 34 80Z'), _fill(p.tail));
    _oval(canvas, 44, 88, 31, 28, p.body);
    _oval(canvas, 58, 89, 17, 23, look.pattern == 'belly' ? p.belly : Color.lerp(p.body, Colors.white, .22)!);
    // A raised wing is behind the head.
    if (happy) _raisedWing(canvas, p);

    canvas.save();
    _turn(canvas, 48, 66, head);
    if (!hat) _crest(canvas, p);
    _oval(canvas, 50, 45, 28, 27, p.body);
    if (const {'sunset', 'slate', 'ocean'}.contains(look.color)) _oval(canvas, 62, 42, 13, 12.5, p.patch);
    if (look.color == 'sky' || look.color == 'mint') {
      canvas.drawPath(_d('M54 20C68 20 77 31 77 42C68 36 58 32 50 30C49 24 50 21 54 20Z'), _fill(p.patch));
    }
    if (look.color == 'berry') canvas.drawPath(_d('M34 26C44 14 66 16 75 31C62 26 46 26 34 26Z'), _fill(p.patch));
    if (look.pattern == 'spots') {
      _oval(canvas, 54, 56, 8.5, 7, p.cheek);
    } else {
      _oval(canvas, 55, 55, 5.5, 3.3, const Color(0xB3FF8F8A));
    }
    _eye(canvas, p);
    _beak(canvas, p);
    _accessory(canvas);
    canvas.restore();

    if (!happy) {
      canvas
        ..drawPath(_d('M16 80C28 68 52 74 54 94C40 104 20 98 16 80Z'), _fill(p.wing))
        ..drawPath(_d('M25 84C34 81 43 85 46 92M27 91C33 89 39 91 42 95'), _stroke(const Color(0x73FFFFFF), 1.8));
    }
    canvas.restore();
  }

  void _raisedWing(Canvas canvas, Plumage p) {
    canvas.save();
    _turn(canvas, 40, 84, wing);
    canvas.drawPath(
      _d('M34 90C10 82 0 60 3 42C9 50 12 52 17 52C16 58 18 61 23 62C22 67 26 70 31 70C40 72 46 80 46 86Z'),
      _fill(p.wing),
    );
    canvas.restore();
  }

  void _crest(Canvas canvas, Plumage p) {
    final fill = _fill(p.crest);
    canvas.save();
    _turn(canvas, 48, 24, crest);
    switch (look.topper) {
      case 'sprout':
        canvas.drawPath(_d('M45 23C38 8 49 -3 66 3C56 5 53 12 60 21Z'), fill);
      case 'antenna':
        canvas
          ..drawPath(_d('M45 22C36 12 33 2 35 -6C42 3 51 9 55 20Z'), fill)
          ..drawPath(_d('M54 19C51 9 54 0 62 -4C59 5 62 12 63 22Z'), fill);
      case 'ears':
        canvas
          ..drawPath(_d('M31 33C22 24 11 25 3 33C14 32 22 38 26 47Z'), fill)
          ..drawPath(_d('M37 26C28 15 17 13 8 17C19 19 27 24 30 36Z'), fill);
      case 'bow':
        final feather = _stroke(const Color(0x24000000), .8);
        for (final (angle, extra) in const [(-58.0, 0.0), (-32.0, 1.0), (-7.0, 2.0), (18.0, 1.0), (42.0, 0.0)]) {
          final path = _d('M44 20C40 8 43 ${-1 - extra} 50 ${-4 - extra}C55 ${3 - extra} 54 12 53 20Z');
          canvas.save();
          _turn(canvas, 48, 34, angle);
          canvas
            ..drawPath(path, fill)
            ..drawPath(path, feather)
            ..restore();
        }
    }
    canvas.restore();
  }

  void _eye(Canvas canvas, Plumage p) {
    if (asleep) {
      canvas.drawPath(_d('M55 41Q61 46 67 41'), _stroke(_ink, 2.8));
      return;
    }
    if (happy) {
      _oval(canvas, 61, 40, 8, 8, Colors.white);
      canvas.drawPath(_d('M56 42Q61 35 66 42'), _stroke(_ink, 3));
      return;
    }
    final r = look.eyes == 'wide' ? 9.2 : 7.4;
    final q = look.eyes == 'wide' ? 5.6 : 4.6;
    canvas
      ..save()
      ..translate(61, 40)
      ..scale(1, eyeOpen)
      ..translate(-61, -40);
    _oval(canvas, 61, 40, r, r, Colors.white);
    _oval(canvas, 62 + glance.dx, 40 + glance.dy, q, q, _ink);
    _oval(canvas, 63.8 + glance.dx, 38 + glance.dy, 1.7, 1.7, Colors.white);
    if (look.eyes == 'sleepy') {
      // The lid: the upper half, a touch wider than the eye.
      canvas
        ..drawArc(
          Rect.fromCircle(center: const Offset(61, 39.2), radius: r + .6),
          math.pi,
          math.pi,
          true,
          _fill(p.body),
        )
        ..drawLine(Offset(61 - r, 39.2), Offset(61 + r, 39.2), _stroke(_ink, 1.6));
    }
    canvas.restore();
  }

  void _beak(Canvas canvas, Plumage p) {
    canvas
      ..save()
      ..translate(69, 46)
      ..scale(p.beakScale)
      ..translate(-69, -46)
      ..save();
    _turn(canvas, 70, 54, 14 * beak);
    final drop = 54 + 5 * beak;
    canvas
      ..drawPath(_d('M69 54C77 $drop 84 57 83 63C77 68 69 65 66 58Z'), _fill(p.low))
      ..restore();
    final upper = _d(
      'M69 29C85 26 97 39 94 55C93 63 87 67 81 65C83 58 80 54 74 53C71 52 68 50 67 47C70 41 70 35 69 29Z',
    );
    canvas
      ..drawPath(upper, _fill(p.beak))
      ..drawPath(upper, _stroke(const Color(0x29000000), 1))
      ..drawPath(_d('M74 33C83 33 89 39 90 46'), _stroke(const Color(0x73FFFFFF), 2.4));
    _oval(canvas, 73.5, 35.5, 1.5, 2, const Color(0x66000000));
    canvas.restore();
  }

  void _accessory(Canvas canvas) {
    void path(String d, int color) => canvas.drawPath(_d(d), _fill(Color(color)));
    void line(String d, int color, double width) => canvas.drawPath(_d(d), _stroke(Color(color), width));
    void dot(double x, double y, double rx, double ry, int color) => _oval(canvas, x, y, rx, ry, Color(color));
    switch (look.accessory) {
      case 'glasses':
        canvas.drawCircle(const Offset(61, 40.5), 10.5, _stroke(const Color(0xFF1D2433), 2.6));
        line('M51 38L30 36', 0xFF1D2433, 2.6);
        line('M71.5 40L76.5 40', 0xFF1D2433, 2.6);
      case 'headphones':
        line('M36 45C28 20 48 9 66 20', 0xFF2B3440, 5);
        dot(38, 48, 8, 11, 0xFF2B3440);
        dot(36.5, 48, 4, 7, 0xFF77879C);
      case 'scarf':
        path('M24 66C38 76 58 76 72 64L74 73C60 85 36 85 22 74Z', 0xFFFF7D6B);
        path('M32 76L28 96L39 95L42 79Z', 0xFFE35A4C);
      case 'cap':
        path('M27 30C28 8 68 6 75 27C60 22 42 23 27 30Z', 0xFFF2C94C);
        path('M66 21C78 18 90 22 94 28C84 28 76 28 70 28Z', 0xFFE0A81F);
        dot(50, 11, 3.4, 2.8, 0xFFE0A81F);
      case 'santa':
        path('M28 28C30 6 58 0 66 14C50 8 40 14 74 24Z', 0xFFD93A3A);
        path('M26 26C42 17 62 18 76 26L74 33C60 25 42 25 28 33Z', 0xFFFFFFFF);
        dot(66, 14, 5.5, 5.5, 0xFFFFFFFF);
      case 'witch':
        path('M34 25L50 -6L65 24Z', 0xFF3B2A5C);
        dot(50, 26, 30, 5.5, 0xFF3B2A5C);
        line('M36 22Q50 18 64 22', 0xFFF2994A, 3.5);
      case 'party':
        path('M37 23L46 -2L63 20Z', 0xFFFF5FA8);
        line('M41 14L58 15', 0xFFFFD84D, 3);
        dot(46, -2, 4.5, 4.5, 0xFFFFD84D);
    }
  }

  @override
  bool shouldRepaint(ParrotPainter o) =>
      o.look != look ||
      o.head != head ||
      o.crest != crest ||
      o.eyeOpen != eyeOpen ||
      o.happy != happy ||
      o.asleep != asleep ||
      o.glance != glance ||
      o.beak != beak ||
      o.wing != wing ||
      o.small != small ||
      o.framed != framed;
}
