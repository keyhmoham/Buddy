import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../standards/contrast.dart';
import '../theme/theme_chrome.dart';

/// A small tag: a state, a kind, a count.
class AppTag extends StatelessWidget {
  const AppTag(this.label, {super.key, this.icon, this.color});

  final String label;
  final IconData? icon;

  /// What it stands for, when that has a colour of its own.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = color == null ? p.soft : Color.alphaBlend(color!.withValues(alpha: .14), p.card);
    final ink = color == null ? p.onSoft : readableOn(fill, color!, 4.5);
    return Container(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 1)),
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: context.iconSize(12), color: ink), SizedBox(width: context.space(4))],
          Flexible(
            child: Text(
              context.l10n.dataLoose(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small, height: 1.5, fontWeight: context.weight(600), color: ink),
            ),
          ),
        ],
      ),
    );
  }
}
