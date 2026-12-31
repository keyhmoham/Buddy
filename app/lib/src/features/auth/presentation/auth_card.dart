import 'package:flutter/material.dart';

import '../../../design/customization/props/props.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/widgets/soft_card.dart';

/// The card of the sign-in form. With [perch] the parrot holds on to its upper edge there, that far from its end.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.child, this.perch, this.foot = 1});

  final Widget child;
  final double? perch;

  /// How large the feet are.
  final double foot;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      SoftCard(
        lit: true,
        corners: BorderRadius.circular(context.style(ShapeProps.card)),
        padding: context.insets(const EdgeInsets.fromLTRB(20, 24, 20, 16)),
        child: AnimatedSize(
          duration: context.motion(220),
          curve: context.motionCurve,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
      if (perch case final from?)
        PositionedDirectional(
          top: -7 * foot,
          end: from - (_Feet.width / 2 - 10) * foot,
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: context.motion(760),
              // It has to be up before it can hold on.
              curve: const Interval(.6, 1, curve: Curves.easeOutBack),
              builder: (context, t, child) => Transform.scale(scaleY: t, alignment: Alignment.topCenter, child: child),
              child: CustomPaint(size: Size(_Feet.width * foot, _Feet.height * foot), painter: const _Feet()),
            ),
          ),
        ),
    ],
  );
}

/// Two feet with three toes each, bent over an edge.
class _Feet extends CustomPainter {
  const _Feet();
  static const width = 62.0, height = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / width);
    for (final middle in const [13.0, 49.0]) {
      // The outer toes first, spread a little; the middle one lies over them.
      for (final (lean, long) in const [(.24, 15.0), (-.24, 15.0), (0.0, 18.0)]) {
        canvas
          ..save()
          ..translate(middle - lean * 27, 0)
          ..rotate(lean);
        final toe = Rect.fromLTWH(-4.2, 0, 8.4, long);
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(toe, const Radius.circular(4.2)),
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF738098), Color(0xFF343D4D)],
              ).createShader(toe),
          )
          ..drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(-2.2, 2.6, 1.7, long * .36), const Radius.circular(1)),
            Paint()..color = const Color(0x4DFFFFFF),
          )
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Feet old) => false;
}
