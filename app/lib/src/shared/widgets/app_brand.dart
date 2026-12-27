import 'package:flutter/material.dart';

import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';

class AppBrand extends StatelessWidget {
  const AppBrand({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cyan = AppColors.cyanOf(context);
    final size = compact ? 27.0 : 34.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: ShapeDecoration(
            shape: context.style.shapeOf(context.avatarBorderRadius(size)),
            gradient: LinearGradient(colors: [cyan, scheme.primary]),
          ),
          child: Icon(AppIcons.zap, size: context.iconSize(compact ? 18 : 20), color: scheme.onPrimary),
        ),
        SizedBox(width: context.space(10)),
        Flexible(
          child: Text(
            'buddy',
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: TextStyle(
              fontSize: compact ? context.text.lead : context.text.heading,
              fontWeight: context.weight(700),
              letterSpacing: -.6,
              color: scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
