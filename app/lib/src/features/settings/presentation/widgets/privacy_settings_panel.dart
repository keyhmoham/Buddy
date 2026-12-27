import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/providers.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_inputs.dart' show AppChoice;
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/settings_read.dart';

const _audiences = [
  AppChoice('everyone', 'Everyone', icon: AppIcons.globe),
  AppChoice('contacts', 'Contacts only', icon: AppIcons.people),
  AppChoice('nobody', 'Nobody', icon: AppIcons.blocked),
];

const _fields = [
  ('messages', 'Who may message you', AppIcons.chat),
  ('calls_voice', 'Who may voice-call you', AppIcons.phone),
  ('calls_video', 'Who may video-call you', AppIcons.video),
  ('invites', 'Who may invite you', AppIcons.mail),
];

/// Who may reach the person, by what they would do. Everyone may where nothing
/// else is known.
final _privacyProvider =
    AsyncNotifierProvider.autoDispose<_Privacy, Map<String, String>>(
      _Privacy.new,
    );

class _Privacy extends AsyncNotifier<Map<String, String>> {
  @override
  Future<Map<String, String>> build() async {
    final said = await ref.watch(buddyServiceProvider).privacyGet();
    return {
      for (final (key, _, _) in _fields)
        key: _audiences.any((a) => a.value == said[key])
            ? '${said[key]}'
            : 'everyone',
    };
  }

  /// Shown at once; it goes back when the node refuses, which this throws.
  Future<void> set(String key, String audience) async {
    final before = state;
    state = AsyncData({...?before.value, key: audience});
    try {
      await ref.read(buddyServiceProvider).privacySet({key: audience});
    } catch (_) {
      if (ref.mounted) state = before;
      rethrow;
    }
  }
}

/// Who may reach the person, in the settings page.
class PrivacySettingsPanel extends ConsumerWidget {
  const PrivacySettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(_privacyProvider);

    Future<void> set(String key, String audience) async {
      try {
        await ref.read(_privacyProvider.notifier).set(key, audience);
      } catch (e) {
        if (context.mounted) context.showMessage(context.l10n.couldNotSave2(e));
      }
    }

    return SettingsRead(
      read: read,
      onRefresh: () => ref.refresh(_privacyProvider.future),
      children: [
        SettingsGroup(
          caption: context.l10n.whoCanReachYou,
          footer: context.l10n.appliesToEveryoneWhoIsNot,
          children: switch (read.value) {
            null => const [SettingsLoading()],
            final prefs => [
              for (final (key, label, icon) in _fields)
                SettingsChoiceRow<String>(
                  icon: icon,
                  label: context.l10n.data(label),
                  choices: _audiences,
                  value: prefs[key]!,
                  onChanged: (audience) => set(key, audience),
                ),
            ],
          },
        ),
      ],
    );
  }
}
