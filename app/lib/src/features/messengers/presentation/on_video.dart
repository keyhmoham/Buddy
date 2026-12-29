import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../design/theme/style_context.dart';

/// A button that lies on a picture or video: white, whatever the theme.
class OnVideoButton extends StatelessWidget {
  const OnVideoButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
    this.toggled,
    this.color,
  });
  final IconData icon;
  final String label;
  final int count;
  final bool? toggled;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: toggled,
    enabled: onTap != null,
    label: label,
    child: Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: context.iconSize(26),
                  color: (color ?? Colors.white).withValues(alpha: onTap == null ? .4 : 1),
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
                if (count > 0)
                  ExcludeSemantics(
                    child: Text(
                      shortCount(context, count),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.text.small,
                        fontWeight: context.weight(600),
                        shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// How far a video or picture on screen is, from 0 to 1.
class OnVideoLine extends StatelessWidget {
  const OnVideoLine(this.at, {super.key});
  final double at;

  @override
  Widget build(BuildContext context) => Container(
    height: 2.5,
    color: Colors.white30,
    alignment: AlignmentDirectional.centerStart,
    child: FractionallySizedBox(
      widthFactor: at.clamp(0, 1),
      child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
    ),
  );
}
