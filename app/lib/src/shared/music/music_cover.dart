import 'package:flutter/material.dart';

import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/avatar_colors.dart';

/// The picture of a track: audio sent through a chat carries no cover, so each one has the colours of its name, like
/// an avatar without a picture, with a note on it.
class MusicCover extends StatelessWidget {
  const MusicCover({super.key, required this.name, required this.size, this.corner});

  final String name;
  final double size;

  /// Of the cover's corners; a quarter of the size by default.
  final double? corner;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      shape: context.style.shapeOf(context.corners(corner ?? size / 4)),
      gradient: AvatarColors.gradient(name),
    ),
    child: Icon(AppIcons.music, size: context.iconSize(size * .38), color: Colors.white),
  );
}
