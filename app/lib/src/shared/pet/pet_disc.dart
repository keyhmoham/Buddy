import 'package:flutter/material.dart';

import '../../design/theme/app_settings.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/widgets/corner_clip.dart';
import 'pet.dart';
import 'pet_look.dart';

/// A creature someone made, as an avatar: a soft disc in its colour with the
/// creature on it. Still in lists, alive when large (the Expo client's
/// `Avatar` does the same: `size >= 88`).
class PetDisc extends StatelessWidget {
  const PetDisc({
    super.key,
    required this.look,
    required this.size,
    this.borderRadius,
    this.mood = PetMood.idle,
    this.animated,
    this.semanticLabel,
  });

  /// Null is the original creature in the app's accent colour (Decillion's own).
  final PetLook? look;
  final double size;

  /// The pack's avatar shape when omitted.
  final BorderRadius? borderRadius;
  final PetMood mood;

  /// Defaults to alive when large.
  final bool? animated;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final corners = borderRadius ?? context.avatarBorderRadius(size);
    return SizedBox(
      width: size,
      height: size,
      child: CornerClip(
        corners: corners,
        child: ColoredBox(
          color:
              (look != null
                      ? petColorOf(look!.color)
                      : (AppSettingsScope.maybeOf(context)?.accent ?? Theme.of(context).colorScheme.primary))
                  .withAlpha(0x26),
          child: Center(
            child: Pet(
              size: (size * 0.9).roundToDouble(),
              look: look,
              mood: mood,
              animated: animated ?? size >= 88,
              semanticLabel: semanticLabel,
            ),
          ),
        ),
      ),
    );
  }
}
