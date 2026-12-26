import 'package:flutter/material.dart';

import '../theme/theme_chrome.dart';
import 'corner_clip.dart';

/// [child] with a picture over it once it has loaded, cut to the shape avatars
/// have in the theme.
class AvatarFace extends StatelessWidget {
  const AvatarFace({
    super.key,
    required this.size,
    this.foregroundImage,
    this.child,
    this.borderRadius,
  });

  final double size;
  final ImageProvider? foregroundImage;
  final Widget? child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final corners = borderRadius ?? context.avatarBorderRadius(size);
    return CornerClip(
      corners: corners,
      child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (child != null) Center(child: child),
              if (foregroundImage != null)
                Image(
                  // Decode at the size it is shown, not the picture's own.
                  image: ResizeImage.resizeIfNeeded(
                    (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
                    null,
                    foregroundImage!,
                  ),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
            ],
          ),
        ),
    );
  }
}
