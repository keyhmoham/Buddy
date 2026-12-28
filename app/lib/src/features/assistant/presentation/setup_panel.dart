import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/soft_card.dart';
import '../data/assistant_reads.dart';
import 'assistant_common.dart';

/// The setup checklist: what the person's assistant depends on, each Ready,
/// Not checked or Needs setup from the node's real answer, with how to fix
/// it. First-day onboarding ends here; Settings → Your assistant → Setup
/// checklist opens it again.
class SetupPanel extends StatelessWidget {
  const SetupPanel({super.key, this.embedded = false});

  /// Draw the checklist in the settings page instead of its own screen.
  final bool embedded;

  @override
  Widget build(BuildContext context) => LoadedPanel(
    title: context.l10n.setup,
    embedded: embedded,
    read: setupCheckProvider,
    body: (context, data, reload) {
      final items = jsonList(data['items']);
      final required = items.where((i) => i['optional'] != true).toList();
      final optional = items.where((i) => i['optional'] == true).toList();
      final ready = required.where((i) => i['status'] == 'ready').length;
      return _items(context, required, optional, ready);
    },
  );

  Widget _items(
    BuildContext context,
    List<Map<String, dynamic>> required,
    List<Map<String, dynamic>> optional,
    int ready,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final done = required.isEmpty || ready == required.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.lg)),
          child: SoftCard(
            wash: true,
            padding: context.insets(const EdgeInsets.all(AppSpacing.md + 2)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  done ? context.l10n.allSet : context.l10n.ofReady(ready, required.length),
                  style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700), letterSpacing: -.4),
                ),
                SizedBox(height: context.space(2)),
                Text(
                  done ? context.l10n.everythingYourAssistantDependsOnIs : context.l10n.finishTheseSoYourAssistantCan,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                SizedBox(height: context.space(AppSpacing.md)),
                CornerClip(
                  corners: context.corners(12),
                  child: LinearProgressIndicator(minHeight: 8, value: required.isEmpty ? 1 : ready / required.length),
                ),
              ],
            ),
          ),
        ),
        SettingsGroup(
          caption: context.l10n.requiredLabel,
          children: required.isEmpty
              ? [SettingsEmpty(icon: AppIcons.listChecks, title: context.l10n.nothingToSetUp)]
              : [for (final i in required) _SetupTile(item: i)],
        ),
        if (optional.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.optional,
            children: [for (final i in optional) _SetupTile(item: i)],
          ),
      ],
    );
  }
}

class _SetupTile extends StatelessWidget {
  const _SetupTile({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final status = '${item['status']}', fix = '${item['fix'] ?? ''}';
    return QuietTile(
      icon: switch (status) {
        'ready' => AppIcons.circleCheck,
        'needs_setup' => AppIcons.circleAlert,
        _ => AppIcons.circle,
      },
      warning: status == 'needs_setup',
      label: '${item['label']}',
      subtitle: [
        item['detail'],
        if (fix.isNotEmpty && status != 'ready') inLanguage('Fix: $fix', 'راه حل: $fix'),
      ].where((x) => '${x ?? ''}'.isNotEmpty).join('\n'),
      trailing: const SizedBox.shrink(),
    );
  }
}
