import 'package:flutter/material.dart';

import '../../../design/customization/app_style.dart';
import '../../../design/customization/props/props.dart';
import '../../../design/standards/contrast.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/glass_surface.dart';

/// The card of the sign-in form: the one thing on its page, so it is lifted off it, with a breath of the accent at
/// its top. With [perch] the parrot holds on to its upper edge there, that far from its end.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.child, this.perch, this.foot = 1});

  final Widget child;
  final double? perch;

  /// How large the feet are.
  final double foot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette, dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            shape: context.style.shape(
              context.style(ShapeProps.card),
              side: BorderSide(color: p.accent.withValues(alpha: dark ? .16 : .1)),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(p.accent.withValues(alpha: dark ? .1 : .06), p.card),
                p.card,
              ],
              stops: const [0, .45],
            ),
            shadows: [
              BoxShadow(
                color: (dark ? Colors.black : p.accent).withValues(alpha: dark ? .4 : .13),
                blurRadius: 40,
                offset: const Offset(0, 18),
                spreadRadius: -8,
              ),
            ],
          ),
          child: OnCard(
            true,
            child: Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(20, 24, 20, 16)),
              child: AnimatedSize(
                duration: context.motion(220),
                curve: context.motionCurve,
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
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
                builder: (context, t, child) =>
                    Transform.scale(scaleY: t, alignment: Alignment.topCenter, child: child),
                child: CustomPaint(size: Size(_Feet.width * foot, _Feet.height * foot), painter: const _Feet()),
              ),
            ),
          ),
      ],
    );
  }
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

/// The one button of the form, in the light of the accent, with the way on after its name.
class AuthButton extends StatelessWidget {
  const AuthButton({super.key, required this.label, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // As much of the accent as its words can be read on.
    final bright = firstShade(p.accent, p.unread, (c) => contrastRatio(c, p.onUnread) >= 4.5);
    final shape = context.style.shape(context.style(ShapeProps.button));
    return AnimatedOpacity(
      opacity: busy ? .7 : 1,
      duration: context.motion(160),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [bright, Color.lerp(bright, p.unread, .7)!],
          ),
          shadows: [
            BoxShadow(
              color: p.accent.withValues(alpha: .3),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: p.onUnread,
              disabledForegroundColor: p.onUnread,
              shadowColor: Colors.transparent,
              shape: shape,
              side: BorderSide.none,
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: context.text.lead),
            ),
            onPressed: busy ? null : onPressed,
            child: busy
                ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: p.onUnread))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      SizedBox(width: context.space(8)),
                      Icon(AppIcons.arrowRight, size: context.iconSize(20)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
