import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/design_palette.dart';
import 'glass_surface.dart';
import 'page_parts.dart';
import 'row_parts.dart';

/// An icon on a soft square, where a row has no picture.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size,
    this.iconSize = 20,
    this.warning = false,
  });
  final IconData icon;
  /// As large as the pictures of the other rows when it is not said.
  final double? size;
  final double iconSize;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = this.size ?? context.metrics.avatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: warning ? p.warningSoft : p.soft,
        shape: context.style.shape(
          (size * context.style(ShapeProps.iconTile)).roundToDouble(),
        ),
      ),
      child: Icon(
        icon,
        size: context.iconSize(iconSize),
        color: warning ? p.onWarningSoft : p.onSoft,
      ),
    );
  }
}

/// A letter in place of a missing picture.
class LetterTile extends StatelessWidget {
  const LetterTile(this.text, {super.key, this.size});
  final String text;

  /// As large as the pictures of rows when null.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = this.size ?? context.metrics.avatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: p.avatar,
        shape: context.style.shapeOf(context.avatarBorderRadius(size)),
      ),
      child: Text(
        text.trim().isEmpty ? '?' : text.trim().characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: size >= 36
              ? context.text.lead * math.max(1, size / 60)
              : size * .42,
          fontWeight: context.weight(700),
          color: p.onAvatar,
        ),
      ),
    );
  }
}

/// A tick after a name the network has checked.
class VerifiedMark extends StatelessWidget {
  const VerifiedMark({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      child: Container(
        width: 14,
        height: 14,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
        child: Icon(AppIcons.check, size: context.iconSize(11), color: p.card),
      ),
    );
  }
}

/// A place to go, as a white tile with its icon.
class PlaceTile extends StatelessWidget {
  const PlaceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GlassSurface(
      borderRadius: context.corners(AppShape.inner),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // Room for the longest name on one line of a phone.
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 12, end: 6)),
          child: Row(
            children: [
              IconTile(icon, size: 36),
              SizedBox(width: context.space(10)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.titleStyle(context).copyWith(height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
