import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../theme/style_context.dart';
import 'page_tiles.dart';
import 'row_parts.dart';

/// Nothing to show in a panel, a tab or a pane: an icon, what is missing, and
/// a line on it. [compact] is for side rails and narrow panes.
class PanelEmpty extends StatelessWidget {
  const PanelEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.compact = false,
    this.warning = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool compact;

  /// Something went wrong: an amber icon.
  final bool warning;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: context.insets(EdgeInsets.symmetric(horizontal: compact ? 16 : 24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconRings(
            size: compact ? 44 : 64,
            color: warning ? context.palette.warning : null,
            child: IconTile(icon, size: compact ? 44 : 64, iconSize: compact ? 20 : 28, warning: warning),
          ),
          SizedBox(height: compact ? context.space(10) : context.space(14)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: compact ? context.text.body : context.text.lead,
              fontWeight: context.weight(700),
              height: 1.5,
              color: context.palette.ink,
            ),
          ),
          Text(message, textAlign: TextAlign.center, style: AppRow.subtitleStyle(context)),
        ],
      ),
    ),
  );
}
