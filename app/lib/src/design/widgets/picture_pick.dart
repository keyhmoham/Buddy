import 'package:flutter/material.dart';

import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import '../tokens/theme_surface.dart';
import 'avatar_face.dart';

/// The picture someone chooses for what they are making: a camera until there
/// is one, in the shape every avatar has.
class PicturePick extends StatelessWidget {
  const PicturePick({
    super.key,
    required this.picture,
    required this.onTap,
    this.onClear,
    this.size = 60,
    this.label,
  });

  /// What was chosen. A file that is not a picture shows the camera, not an
  /// error; the server refuses it properly.
  final ImageProvider? picture;
  final VoidCallback onTap;

  /// Long press: take it back.
  final VoidCallback? onClear;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final corners = context.avatarBorderRadius(size);
    final shape = context.style.shapeOf(corners);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        onLongPress: onClear,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          foregroundImage: picture,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: shape,
            ),
            child: Center(
              child: Icon(
                AppIcons.camera,
                size: size * .4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
