import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import 'page_parts.dart';
import 'row_parts.dart';

/// The top of a panel: its name, a line on what it is for, and its buttons.
class PanelHeader extends StatelessWidget {
  const PanelHeader({super.key, required this.title, this.subtitle = '', this.actions = const [], this.onClose});

  final String title, subtitle;

  /// [RoundAction]s. A panel's main button goes to its end, not up here.
  final List<Widget> actions;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: context.palette.ink),
              ),
            ),
            if (subtitle.isNotEmpty)
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
          ],
        ),
      ),
      for (final a in actions) ...[SizedBox(width: context.space(4)), a],
      if (onClose != null) ...[
        SizedBox(width: context.space(4)),
        RoundAction(icon: AppIcons.close, tooltip: context.l10n.close, onPressed: onClose),
      ],
    ],
  );
}
