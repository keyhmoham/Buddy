import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../standards/contrast.dart';
import 'shapes.dart';

/// The light of the accent: what makes the one main button of a page and the
/// one card it is about stand out from the quiet rest.
///
/// Its strength is [SurfaceProps.light]; at 0 both are flat.
extension StyleLight on AppStyle {
  double get light => this(SurfaceProps.light);

  /// The fill of the main button, from as much of the accent as its words can
  /// be read on to its own deeper colour; null when it is flat.
  LinearGradient? get mainFill {
    if (light <= 0 || this(ControlProps.button) != ButtonTone.accent) return null;
    final p = palette, least = this(ColorProps.textContrast);
    final bright = Color.lerp(
      p.unread,
      firstShade(p.accent, p.unread, (c) => contrastRatio(c, p.onUnread) >= least),
      light,
    )!;
    return LinearGradient(
      begin: AlignmentDirectional.topStart,
      end: AlignmentDirectional.bottomEnd,
      colors: [bright, Color.lerp(bright, p.unread, .7)!],
    );
  }

  /// Under the main button.
  BoxShadow get mainGlow => BoxShadow(
    color: palette.accent.withValues(alpha: .3 * light),
    blurRadius: 18,
    spreadRadius: -4,
    offset: const Offset(0, 7),
  );

  /// The fill of a card that stands out: a breath of [accent] at its top.
  LinearGradient cardLight(Color fill, {Color? accent}) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.alphaBlend((accent ?? palette.accent).withValues(alpha: (dark ? .1 : .07) * light), fill),
      fill,
    ],
    stops: const [0, .6],
  );

  /// Its edge, unless the theme has one for every card.
  BorderSide cardEdge({Color? accent}) {
    final own = line(ShapeProps.cardLine);
    return own != BorderSide.none || light <= 0
        ? own
        : BorderSide(color: (accent ?? palette.accent).withValues(alpha: (dark ? .18 : .12) * light));
  }

  /// Its shadow: wide, soft and in the accent, so it reads as light and not as
  /// dirt.
  List<BoxShadow> cardGlow({Color? accent}) => [
    ...shadow(SurfaceProps.cardShadow),
    if (light > 0)
      BoxShadow(
        color: (dark ? Colors.black : accent ?? palette.accent).withValues(alpha: (dark ? .4 : .13) * light),
        blurRadius: 40,
        spreadRadius: -8,
        offset: const Offset(0, 18),
      ),
  ];
}

/// Lays the light on a filled button, a round one too. It is the background of
/// every one, and looks which fill the button got: a tonal, a dangerous or a waiting one
/// keeps its own.
class LitFill extends StatelessWidget {
  const LitFill({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = AppStyle.of(context);
    final button = context.findAncestorWidgetOfExactType<Material>();
    final fill = button?.color == style.palette.unread ? style.mainFill : null;
    if (fill == null) return child;
    final shape = button!.shape ?? const StadiumBorder();
    return CustomPaint(
      painter: _Glow(shape, style.mainGlow, Directionality.maybeOf(context)),
      child: Ink(
        decoration: ShapeDecoration(shape: shape, gradient: fill),
        child: child,
      ),
    );
  }
}

/// A shadow round [shape] only. The fill of a button is painted on its
/// [Material], before this, so it must not be covered.
class _Glow extends CustomPainter {
  const _Glow(this.shape, this.shadow, this.direction);
  final ShapeBorder shape;
  final BoxShadow shadow;
  final TextDirection? direction;

  @override
  void paint(Canvas canvas, Size size) {
    final button = Offset.zero & size;
    final far = shadow.blurRadius * 2 + shadow.offset.distance;
    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(button.inflate(far)),
          shape.getOuterPath(button, textDirection: direction),
        ),
      )
      ..drawPath(
        shape.getOuterPath(button.shift(shadow.offset).inflate(shadow.spreadRadius), textDirection: direction),
        shadow.toPaint(),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Glow old) => old.shape != shape || old.shadow != shadow || old.direction != direction;
}
