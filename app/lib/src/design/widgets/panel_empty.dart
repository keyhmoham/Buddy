import 'package:flutter/material.dart';

import '../tokens/app_text.dart';
import '../tokens/design_palette.dart';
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
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTile(
            icon,
            size: compact ? 44 : 64,
            iconSize: compact ? 20 : 28,
            warning: warning,
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: compact ? AppText.body : AppText.lead,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: context.palette.ink,
            ),
          ),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppRow.subtitleStyle(context),
          ),
        ],
      ),
    ),
  );
}
