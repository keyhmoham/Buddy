import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/material_theme.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import 'surface_box.dart';

/// The colours of a floating button, for one that is drawn by hand.
abstract final class AppFab {
  static (Color fill, Color ink) colorsOf(
    BuildContext context, {
    bool danger = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return danger
        ? (scheme.errorContainer, scheme.onErrorContainer)
        : context.style.fabColors;
  }

  /// The outline of a floating button.
  static OutlinedBorder shapeOf(BuildContext context, {bool mini = false}) =>
      context.style.shape(
        context.style(mini ? ShapeProps.fabSmall : ShapeProps.fab),
        side: context.style.line(ShapeProps.buttonLine),
      );
}

/// The app's floating button: an icon, or an icon and a word.
class SkyFab extends StatelessWidget {
  const SkyFab({
    super.key,
    required this.onPressed,
    this.icon,
    this.label,
    this.tooltip,
    this.heroTag,
    this.mini = false,
    this.danger = false,
    this.circle = false,
  });

  final VoidCallback? onPressed;
  final IconData? icon;
  final String? label;
  final String? tooltip;
  final Object? heroTag;
  final bool mini;
  final bool danger;

  /// A round button (icon only), to sit with round controls in a row.
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final (fill, ink) = AppFab.colorsOf(context, danger: danger);
    final shape = circle
        ? CircleBorder(side: style.line(ShapeProps.buttonLine))
        : AppFab.shapeOf(context, mini: mini);
    final content = label == null
        ? Icon(icon ?? AppIcons.plus)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: context.iconSize(18)),
                SizedBox(width: mini ? context.space(6) : context.space(8)),
              ],
              Text(label!),
            ],
          );
    Widget button = SurfaceBox(
      color: fill,
      shape: shape,
      shadows: style.shadow(SurfaceProps.buttonShadow),
      onTap: onPressed,
      accent: ink,
      child: IconTheme.merge(
        data: IconThemeData(
          color: ink,
          size: context.iconSize(mini ? 20 : 22),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: ink,
            fontWeight: fontWeight(style(TextProps.titleWeight)),
            fontSize: context.text.label,
          ),
          child: Padding(
            padding: label == null
                ? context.insets(const EdgeInsets.all(10))
                : context.insetsDirectional(
                    EdgeInsetsDirectional.fromSTEB(12, 10, mini ? 14 : 16, 10),
                  ),
            child: content,
          ),
        ),
      ),
    );
    if (heroTag != null) button = Hero(tag: heroTag!, child: button);
    if (tooltip == null || tooltip!.isEmpty) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
