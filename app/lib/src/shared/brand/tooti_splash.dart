import 'package:flutter/material.dart';

import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';
import 'app_brand.dart';
import 'tooti_bird.dart';

/// What stands on the screen until the app knows who is there. The same picture at the same place as the launch
/// screens before it (web/index.html, Android's launch_background, iOS' LaunchScreen), so nothing jumps.
class TootiSplash extends StatelessWidget {
  const TootiSplash({super.key});

  /// Of the disc, in every one of them.
  static const disc = 176.0;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Center(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          BirdOnDisc(size: disc, rings: context.palette.accent.withValues(alpha: .1)),
          Positioned(
            top: disc + context.space(52),
            child: Text(
              tootiName,
              style: TextStyle(
                fontSize: context.text.title,
                fontWeight: context.weight(700),
                color: context.palette.ink,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
