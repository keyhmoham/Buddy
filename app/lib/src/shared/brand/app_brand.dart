import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/theme_chrome.dart';
import 'tooti_bird.dart';

/// The app's name in the language being shown.
String get tootiName => inLanguage('Tooti', 'طوطی');

/// The logo as a sign before a title or a name: the parrot on its light tile, with the corners the theme gives to
/// pictures. It is never mirrored.
class TootiLogo extends StatelessWidget {
  const TootiLogo({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: context.style.shapeOf(context.avatarBorderRadius(size)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: TootiColors.tile,
          ),
        ),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: context.style.shapeOf(context.avatarBorderRadius(size))),
          child: const CustomPaint(painter: BirdPainter()),
        ),
      ),
    ),
  );
}

/// The logo and the name beside it.
class AppBrand extends StatelessWidget {
  const AppBrand({super.key, this.color, this.compact = false});

  /// Of the name; the ink of the page when null.
  final Color? color;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TootiLogo(size: compact ? 24 : 40),
      SizedBox(width: context.space(compact ? 8 : 12)),
      Flexible(
        child: Text(
          tootiName,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: TextStyle(
            fontSize: compact ? context.text.body : context.text.title,
            fontWeight: context.weight(700),
            color: color ?? context.palette.ink,
          ),
        ),
      ),
    ],
  );
}
