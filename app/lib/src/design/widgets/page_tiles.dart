import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/light.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import 'glass_surface.dart';
import 'page_metrics.dart';
import 'row_parts.dart';

/// An icon on a soft square, where a row has no picture.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size, this.iconSize = 20, this.warning = false, this.danger = false});
  final IconData icon;

  /// As large as the pictures of the other rows when it is not said.
  final double? size;
  final double iconSize;
  final bool warning;

  /// Something is broken and waits for the person.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = this.size ?? context.metrics.avatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: danger
            ? p.danger.withValues(alpha: .12)
            : warning
            ? p.warningSoft
            : p.soft,
        shape: context.style.shape((size * context.style(ShapeProps.iconTile)).roundToDouble()),
      ),
      child: Icon(
        icon,
        size: context.iconSize(iconSize),
        color: danger
            ? p.danger
            : warning
            ? p.onWarningSoft
            : p.onSoft,
      ),
    );
  }
}

/// The rings round a picture that stands alone, as they are round the parrot of
/// the sign-in page: an empty place is quiet, not broken.
class IconRings extends StatelessWidget {
  const IconRings({super.key, required this.child, this.size = 64, this.color});
  final Widget child;

  /// How large [child] is.
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = context.style, light = style.light;
    if (light <= 0) return child;
    final tint = color ?? context.palette.accent;
    Widget ring(double grow, double alpha) => Positioned(
      left: -grow,
      right: -grow,
      top: -grow,
      bottom: -grow,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tint.withValues(alpha: alpha * light),
          shape: style.shape((size + 2 * grow) * style(ShapeProps.iconTile)),
        ),
      ),
    );
    // The inner ring takes room, the outer one lies under what is around.
    final near = size * .16;
    return Padding(
      padding: EdgeInsets.all(near),
      child: Stack(clipBehavior: Clip.none, children: [ring(size * .34, .05), ring(near, .07), child]),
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
  const PlaceTile({super.key, required this.icon, required this.label, required this.onTap});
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
