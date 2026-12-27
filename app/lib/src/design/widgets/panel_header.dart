import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_spacing.dart';
import '../tokens/theme_surface.dart';
import 'sky_ui.dart';

/// Responsive header for the app's modal panels. On wide screens the icon +
/// title + subtitle sit on one line with the actions beside them; on narrow
/// screens the title row stays on top and the actions wrap below, so nothing
/// gets squeezed or clipped on mobile bottom sheets.
///
/// Uses the shared sky badge (circular primary→cyan gradient) so every panel
/// matches the workspace switcher / You tab voice.
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.onClose,
    this.inlineActions = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final VoidCallback? onClose;

  /// On narrow screens keep [actions] in the title row (before the close
  /// button) instead of wrapping them below. Use for a few small icon buttons.
  final bool inlineActions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final rail = box.maxWidth < 380;
        final heading = SkySectionHeader(
          icon: icon,
          title: title,
          subtitle: subtitle,
          dense: rail,
          actions: inlineActions ? actions : const [],
          onClose: box.maxWidth < 560 ? onClose : null,
        );

        final actionRow = [
          for (final a in actions) ...[a, if (a != actions.last) SizedBox(width: context.space(AppSpacing.xs))],
          if (box.maxWidth >= 560 && onClose != null) ...[
            if (actions.isNotEmpty) SizedBox(width: context.space(AppSpacing.xs)),
            IconButton(
              tooltip: context.l10n.close,
              onPressed: onClose,
              style: IconButton.styleFrom(backgroundColor: context.surfaceColor(SurfaceRole.inset)),
              icon: const Icon(AppIcons.close),
            ),
          ],
        ];

        if (box.maxWidth >= 560) {
          return Row(
            children: [
              Expanded(
                child: SkySectionHeader(icon: icon, title: title, subtitle: subtitle, dense: false),
              ),
              ...actionRow,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            if (actions.isNotEmpty && !inlineActions) ...[
              SizedBox(height: context.space(AppSpacing.sm)),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(
                  spacing: context.space(AppSpacing.xs),
                  runSpacing: context.space(AppSpacing.xs),
                  children: actions,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
