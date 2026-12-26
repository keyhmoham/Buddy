import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/messenger_plugins/plugin_contract.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/theme/shapes.dart';

class Notice extends StatelessWidget {
  const Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: s.secondaryContainer,
      padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs)),
      child: Row(children: [
        Icon(icon, size: context.iconSize(18), color: s.onSecondaryContainer),
        SizedBox(width: context.space(AppSpacing.xs)),
        Expanded(child: Text(text, style: TextStyle(color: s.onSecondaryContainer, fontSize: context.text.label))),
      ]),
    );
  }
}

class DayChip extends StatelessWidget {
  const DayChip({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.sm)),
      child: Center(
        child: Container(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 4)),
          decoration: ShapeDecoration(color: context.surfaceColor(SurfaceRole.inset), shape: context.style.shapeOf(context.corners(999))),
          child: Text(label, style: TextStyle(color: s.onSurfaceVariant, fontSize: context.text.small, fontWeight: context.weight(600))),
        ),
      ),
    );
  }
}

class UnreadDivider extends StatelessWidget {
  const UnreadDivider({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('unread-divider'),
      padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.md)),
      child: Row(children: [
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
        Padding(padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.sm)), child: Text(count == 1 ? context.l10n.n1UnreadMessage : context.l10n.unreadMessages(count), style: TextStyle(color: s.primary, fontSize: context.text.small, fontWeight: context.weight(700)))),
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
      ]),
    );
  }
}

class AttachSheet extends StatelessWidget {
  const AttachSheet({required this.photos, required this.files, required this.poll, required this.extra, required this.platformName});
  final bool photos, files, poll;
  final List<ComposerEntry> extra;
  final String platformName;

  static IconData _icon(String name) => switch (name) {
        'poll' => AppIcons.chartBar,
        'location' => AppIcons.mapPin,
        'link' => AppIcons.link,
        'star' => AppIcons.starFilled,
        'bolt' => AppIcons.zap,
        'gift' => AppIcons.gift,
        _ => AppIcons.puzzle,
      };

  @override
  Widget build(BuildContext context) {
    final tiles = <(String, IconData, String)>[
      if (photos) ('media', AppIcons.images, appL10n.data('Photo or video')),
      if (files) ('file', AppIcons.file, appL10n.data('File')),
      if (poll) ('poll', AppIcons.chartBar, appL10n.data('Poll')),
      for (final e in extra) ('plugin:${e.id}', _icon(e.icon), e.label),
    ];
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.sendTo(platformName), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700))),
          SizedBox(height: context.space(AppSpacing.sm)),
          if (tiles.isEmpty) Text(context.l10n.thisChatTakesTextOnly, style: TextStyle(color: scheme.onSurfaceVariant)),
          Wrap(spacing: context.space(AppSpacing.sm), runSpacing: context.space(AppSpacing.sm), children: [
            for (final t in tiles)
              SizedBox(
                width: 96,
                child: InkWell(
                  key: ValueKey('attach-${t.$1}'),
                  customBorder: context.style.shape(AppSpacing.sm),
                  onTap: () => Navigator.pop(context, t.$1),
                  child: Padding(
                    padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xs)),
                    child: Column(children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: ShapeDecoration(color: scheme.primaryContainer, shape: context.style.shapeOf(context.corners(20))),
                        child: Icon(t.$2, color: scheme.onPrimaryContainer),
                      ),
                      SizedBox(height: context.space(6)),
                      Text(t.$3, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: context.text.label)),
                    ]),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
