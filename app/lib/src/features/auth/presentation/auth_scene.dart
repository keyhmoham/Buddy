import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/props/props.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../shared/brand/app_brand.dart';
import '../../../shared/brand/tooti_bird.dart';
import '../../../shared/brand/tooti_parrot.dart';
import '../../../shared/widgets/network_mark.dart';
import '../../../shared/widgets/platform_traits.dart';

/// What the person is doing on the sign-in page; the parrot answers to it.
@immutable
class AuthMoment {
  const AuthMoment({
    this.creating = false,
    this.name = '',
    this.secret = false,
    this.writing = false,
    this.busy = false,
    this.failed = false,
  });

  final bool creating;

  /// The handle or email as far as it is written.
  final String name;

  /// They are in the password: it does not look, and never says a letter of it.
  final bool secret;

  /// They are in another field.
  final bool writing;
  final bool busy, failed;

  /// What the parrot says. As parrots do, it repeats a name twice.
  String get words {
    if (busy) return inLanguage('One moment…', 'یک لحظه…');
    if (secret) return inLanguage('I’m not looking.', 'من نگاه نمی‌کنم.');
    if (failed) return inLanguage('Let’s try that again.', 'یک بار دیگر امتحان کنیم.');
    final short = name.trim().split('@').firstWhere((part) => part.isNotEmpty, orElse: () => '');
    if (short.isNotEmpty) {
      final said = short.characters.length > 9 ? '${short.characters.take(9)}…' : short;
      // Set apart, so that a Latin name does not turn the marks around it in Persian.
      return '\u2068$said\u2069! \u2068$said\u2069!';
    }
    return creating
        ? inLanguage('New here? Welcome!', 'تازه آمده‌اید؟ خوش آمدید!')
        : inLanguage('Hello! Welcome.', 'سلام! خوش آمدید.');
  }

  /// Along the line that is being written, and down to it.
  Offset get look => writing ? Offset((name.length / 9 - 1).clamp(-1, 1).toDouble(), .9) : Offset.zero;
}

/// The top of the page on a phone: the name, what Tooti is for, and the parrot, who stands behind the form under it.
class AuthScene extends StatelessWidget {
  const AuthScene({super.key, required this.moment, required this.title, required this.text, this.low = false});

  final AuthMoment moment;
  final String title, text;

  /// There is little room, as over a keyboard: only the parrot and what it says.
  final bool low;

  static double _disc(bool low) => low ? 92 : 156;

  /// How far from the end of the page the middle of the parrot's body is, where it stands on the form.
  static double perch(BuildContext context, {required bool low}) => context.space(low ? 12 : 16) + _disc(low) * .44;

  @override
  Widget build(BuildContext context) {
    final p = context.palette, rtl = Directionality.of(context) == TextDirection.rtl;
    final disc = _disc(low);
    // Behind the form it stands, so its lowest part is not seen.
    final sunk = disc * .13;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: context.space(4), end: context.space(low ? 12 : 16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        // From the end to the start: the parrot is drawn first, and its rings lie under what it says.
        textDirection: rtl ? TextDirection.ltr : TextDirection.rtl,
        children: [
          SizedBox(
            width: disc,
            height: disc - sunk + context.space(low ? 12 : 24),
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: disc + context.space(24),
              child: Padding(
                padding: context.insets(EdgeInsets.only(top: low ? 12 : 24)),
                child: _Rising(
                  child: TootiParrot(
                    size: disc,
                    flip: !rtl,
                    look: moment.look,
                    hides: moment.secret && !moment.busy,
                    says: moment.words,
                    rings: p.accent.withValues(alpha: .09),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: context.space(low ? 12 : 16)),
          Expanded(
            child: Padding(
              padding: context.insets(EdgeInsets.only(bottom: low ? 28 : 20)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!low) ...[
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.text.title,
                          height: 1.3,
                          fontWeight: context.weight(700),
                          color: p.ink,
                        ),
                      ),
                    ),
                    SizedBox(height: context.space(4)),
                    Text(
                      text,
                      style: TextStyle(fontSize: context.text.body, height: 1.5, color: p.secondary),
                    ),
                    SizedBox(height: context.space(12)),
                  ],
                  Align(alignment: AlignmentDirectional.centerEnd, child: ParrotWords(moment.words)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The side of a wide window: the parrot in its sky, with messages of the networks it brings together.
class AuthPicture extends StatelessWidget {
  const AuthPicture({super.key, required this.moment, required this.text, this.title, this.networks = true});

  final AuthMoment moment;
  final String text;

  /// The name of a platform of its own, in place of Tooti's logo.
  final String? title;
  final bool networks;

  /// The ones that work today, as on the landing page.
  static const _shown = ['telegram', 'whatsapp', 'discord', 'slack'];

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = context.style.shape(context.style(ShapeProps.card));
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: dark ? TootiColors.night : TootiColors.sky,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final disc = (box.maxHeight * .54).clamp(160.0, box.maxWidth * .56);
            final start = box.maxWidth * .07, bottom = -disc * .12;
            // Where each message floats, from the middle of the disc, in its radii.
            Widget message(String id, double x, double y) => PositionedDirectional(
              start: start + disc / 2 * (1 + x),
              bottom: bottom + disc / 2 * (1 + y),
              child: _NetworkMessage(id),
            );
            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                PositionedDirectional(
                  start: start,
                  bottom: bottom,
                  child: _Rising(
                    child: TootiParrot(
                      size: disc,
                      flip: rtl,
                      look: moment.look,
                      hides: moment.secret && !moment.busy,
                      says: moment.words,
                      rings: Colors.white.withValues(alpha: .1),
                    ),
                  ),
                ),
                if (networks) ...[
                  message(_shown[0], -.96, 1.08),
                  message(_shown[1], .06, 1.3),
                  message(_shown[2], .92, .78),
                  message(_shown[3], 1.0, -.6),
                ],
                PositionedDirectional(
                  start: start + disc * .95,
                  bottom: bottom + disc * .5,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth - start - disc * .95 - context.space(12)),
                    child: ParrotWords(moment.words, fromStart: true),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Padding(
                    padding: context.insets(const EdgeInsets.all(32)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title case final name?)
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: context.text.title,
                              fontWeight: context.weight(700),
                              color: Colors.white,
                            ),
                          )
                        else
                          const AppBrand(color: Colors.white),
                        SizedBox(height: context.space(20)),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Text(
                            text,
                            style: TextStyle(
                              fontSize: context.text.heading,
                              height: 1.6,
                              fontWeight: context.weight(600),
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Comes up from behind what it stands behind, once.
class _Rising extends StatelessWidget {
  const _Rising({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: 0),
    duration: context.motion(620),
    curve: Curves.easeOutBack,
    builder: (context, down, child) => FractionalTranslation(translation: Offset(0, .3 * down), child: child),
    child: child,
  );
}

/// What the parrot says, in a bubble that points at its beak.
class ParrotWords extends StatelessWidget {
  const ParrotWords(this.words, {super.key, this.fromStart = false});
  final String words;

  /// The parrot is before the bubble, not after it.
  final bool fromStart;

  @override
  Widget build(BuildContext context) {
    final p = context.palette, rtl = Directionality.of(context) == TextDirection.rtl;
    // A decoration that follows the typing; the page itself says the same to a reader where it matters.
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _BubblePainter(color: p.card, corner: context.corner(16), tailRight: fromStart == rtl),
        child: AnimatedSize(
          duration: context.motion(180),
          curve: context.motionCurve,
          alignment: fromStart ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 9)),
            child: Text(
              words,
              maxLines: 2,
              style: TextStyle(
                fontSize: fromStart ? context.text.lead : context.text.label,
                height: 1.4,
                fontWeight: context.weight(600),
                color: p.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.color, required this.corner, required this.tailRight});
  final Color color;
  final double corner;
  final bool tailRight;

  @override
  void paint(Canvas canvas, Size size) {
    final x = tailRight ? size.width : 0.0, out = tailRight ? 1 : -1, y = size.height * .5;
    final bubble = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner.clamp(0, size.height / 2))));
    final tail = Path()
      ..moveTo(x - out * 1, y - 7)
      ..quadraticBezierTo(x + out * 4, y - 1, x + out * 10, y + 1)
      ..quadraticBezierTo(x + out * 4, y + 4, x - out * 1, y + 7)
      ..close();
    final whole = Path.combine(PathOperation.union, bubble, tail);
    canvas
      ..drawShadow(whole, Colors.black.withValues(alpha: .35), 3, false)
      ..drawPath(whole, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color || old.corner != corner || old.tailRight != tailRight;
}

/// A message of a network, as far as it can be told from afar: its colour, its name and two lines.
class _NetworkMessage extends StatelessWidget {
  const _NetworkMessage(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget line(double width) => Container(
      width: width,
      height: 5,
      decoration: ShapeDecoration(color: p.track, shape: const StadiumBorder()),
    );
    return ExcludeSemantics(
      child: Container(
        padding: context.insets(const EdgeInsets.fromLTRB(12, 9, 12, 11)),
        decoration: ShapeDecoration(
          color: p.card,
          shape: context.style.shape(context.corner(16)),
          shadows: context.style.shadow(SurfaceProps.floatShadow),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: PlatformTraits.of(id).color, shape: BoxShape.circle),
                ),
                SizedBox(width: context.space(6)),
                Text(
                  networkName(id),
                  style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700), color: p.ink),
                ),
              ],
            ),
            SizedBox(height: context.space(8)),
            line(84),
            SizedBox(height: context.space(5)),
            line(56),
          ],
        ),
      ),
    );
  }
}
