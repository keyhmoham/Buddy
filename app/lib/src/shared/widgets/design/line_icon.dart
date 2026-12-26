import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

/// The app's own line icons, drawn on a 24 by 24 grid with round ends. Chevrons
/// turn with the reading direction.
enum LineIcons {
  search('M4.5 11a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0 -13 0zM16 16l4.5 4.5'),
  close('M6 6l12 12M18 6L6 18'),
  filter('M4 7h9M17 7h3M4 17h3M11 17h9M13 7a2 2 0 1 0 4 0a2 2 0 1 0 -4 0zM7 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0z'),
  bell('M6 16V11a6 6 0 0112 0v5l1.5 2h-15zM10 20.5a2.2 2.2 0 004 0'),
  compose('M12 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-6M10 14l1-4 8-8 3 3-8 8z'),
  spark('M12 3l2 6.5L20.5 12 14 14.5 12 21l-2-6.5L3.5 12 10 9.5z'),
  chat('M4 5h16v11H9l-5 4z'),
  compass('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0zM15.5 8.5l-2 5-5 2 2-5z'),
  chevronBack('M15 5l-7 7 7 7', turns: true),
  chevronForward('M9 5l7 7-7 7', turns: true),
  chevronDown('M5 9l7 7 7-7'),
  pin('M9 4h6l-.8 6 3.3 3.5h-11L9.8 10zM12 13.5V20'),
  blocked('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0zM6 6l12 12'),
  megaphone('M4 10v4h4l8 4V6l-8 4zM19 9.5a4 4 0 010 5'),
  miniApps('M6 4h3a2 2 0 0 1 2 2v3a2 2 0 0 1 -2 2h-3a2 2 0 0 1 -2 -2v-3a2 2 0 0 1 2 -2zM15 4h3a2 2 0 0 1 2 2v3a2 2 0 0 1 -2 2h-3a2 2 0 0 1 -2 -2v-3a2 2 0 0 1 2 -2zM6 13h3a2 2 0 0 1 2 2v3a2 2 0 0 1 -2 2h-3a2 2 0 0 1 -2 -2v-3a2 2 0 0 1 2 -2zM13 16.5a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0z'),
  bot('M8 8h8a3 3 0 0 1 3 3v5a3 3 0 0 1 -3 3h-8a3 3 0 0 1 -3 -3v-5a3 3 0 0 1 3 -3zM12 8V4.5M9.5 13v1M14.5 13v1'),
  palette('M12 3.5a8.5 8.5 0 100 17c2 0 1.5-2 1-3-.6-1.3.3-2.5 2-2.5h2.5c2 0 3-1.3 3-3 0-4.7-3.8-8.5-8.5-8.5zM7 11a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM11 7.5a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM15 10a1 1 0 1 0 2 0a1 1 0 1 0 -2 0z'),
  feed('M6 5h12a2 2 0 0 1 2 2v2a2 2 0 0 1 -2 2h-12a2 2 0 0 1 -2 -2v-2a2 2 0 0 1 2 -2zM4 15h16M4 19h10'),
  hub('M9.5 12a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0zM3 6a2 2 0 1 0 4 0a2 2 0 1 0 -4 0zM17 6a2 2 0 1 0 4 0a2 2 0 1 0 -4 0zM3 18a2 2 0 1 0 4 0a2 2 0 1 0 -4 0zM17 18a2 2 0 1 0 4 0a2 2 0 1 0 -4 0zM6.5 7.5l3.5 3M17.5 7.5l-3.5 3M6.5 16.5l3.5-3M17.5 16.5l-3.5-3'),
  person('M8 8a4 4 0 1 0 8 0a4 4 0 1 0 -8 0zM4.5 20a7.5 7.5 0 0115 0'),
  plus('M12 5v14M5 12h14'),
  at('M8.4 12a3.6 3.6 0 1 0 7.2 0a3.6 3.6 0 1 0 -7.2 0zM15.6 8.4v4.8c0 3 4.4 2.4 4.4-1.2a8 8 0 10-3.2 6.4'),
  mic('M12 3.5h0a3 3 0 0 1 3 3v5a3 3 0 0 1 -3 3h0a3 3 0 0 1 -3 -3v-5a3 3 0 0 1 3 -3zM5.5 11.5a6.5 6.5 0 0013 0M12 18v3'),
  send('M20 4L4 11l6 2.5L20 4zM10 13.5V20l3.5-4.5'),
  more('M11 5a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM11 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM11 19a1 1 0 1 0 2 0a1 1 0 1 0 -2 0z'),
  moreHorizontal('M4 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM11 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0zM18 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0z'),
  lock('M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1 -2.5 2.5h-9a2.5 2.5 0 0 1 -2.5 -2.5v-4a2.5 2.5 0 0 1 2.5 -2.5zM8 11V8a4 4 0 018 0v3'),
  wallet('M7 6h10a3 3 0 0 1 3 3v7a3 3 0 0 1 -3 3h-10a3 3 0 0 1 -3 -3v-7a3 3 0 0 1 3 -3zM14 12.5h6'),
  code('M9 7l-5 5 5 5M15 7l5 5-5 5'),
  info('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0zM12 11v5M12 8v.1'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  people('M5.5 9a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0zM3 19a6 6 0 0112 0M16 6a3.5 3.5 0 010 6.5M17.5 14.5a6 6 0 013.5 4.5'),
  link('M10 14a4 4 0 005.7 0l3-3A4 4 0 0013 5.3l-1 1M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1'),
  image('M7 5h10a3 3 0 0 1 3 3v8a3 3 0 0 1 -3 3h-10a3 3 0 0 1 -3 -3v-8a3 3 0 0 1 3 -3zM7.5 10a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0 -3 0zM5 17l5-4 3 2 3-3 4 4'),
  bellOff('M6 16V11a6 6 0 0110-4.5M18 11v5l1.5 2H8M4 4l16 16'),
  calendar('M7 6h10a3 3 0 0 1 3 3v8a3 3 0 0 1 -3 3h-10a3 3 0 0 1 -3 -3v-8a3 3 0 0 1 3 -3zM4 10.5h16M8.5 3.5v4M15.5 3.5v4'),
  warning('M12 4l9 16H3zM12 10v4M12 17v.1'),
  menu('M4 7h16M4 12h16M4 17h16'),
  clock('M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0zM12 7.5V12l3 2');

  const LineIcons(this.data, {this.turns = false});
  final String data;

  /// Drawn for left to right, and mirrored in a right-to-left page.
  final bool turns;
}

class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, this.size, this.color, this.label});

  final LineIcons icon;

  /// Default to the enclosing [IconTheme], like [Icon].
  final double? size;
  final Color? color;

  /// What a screen reader says; none when the icon only decorates.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 22;
    final ink = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    final drawn = SizedBox.square(
      dimension: side,
      child: CustomPaint(
        painter: _LinePainter(
          icon,
          ink,
          mirrored:
              icon.turns && Directionality.of(context) == TextDirection.rtl,
        ),
      ),
    );
    return label == null
        ? ExcludeSemantics(child: drawn)
        : Semantics(label: label, image: true, child: drawn);
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.icon, this.color, {required this.mirrored});
  final LineIcons icon;
  final Color color;
  final bool mirrored;

  static final _paths = <LineIcons, Path>{};
  static Path _path(LineIcons icon) => _paths[icon] ??= () {
    final out = _PathOut();
    writeSvgPathDataToPath(icon.data, out);
    return out.path;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.save();
    if (mirrored) canvas.translate(size.width, 0);
    canvas.scale(mirrored ? -k : k, k);
    canvas.drawPath(
      _path(icon),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.icon != icon || old.color != color || old.mirrored != mirrored;
}

class _PathOut extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
