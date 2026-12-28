import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/repositories/notify_prefs.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/settings_read.dart';

const _categories = [
  ('rooms', 'Rooms', 'Messages in project rooms', AppIcons.messagesSquare),
  ('chats', 'Chats', 'Direct messages', AppIcons.chat),
  ('calls', 'Calls', 'Incoming call alerts', AppIcons.phone),
  ('invites', 'Invites', 'Project invitations', AppIcons.mail),
];

/// The kinds of notification, in the settings page.
class NotifyPrefsPanel extends ConsumerWidget {
  const NotifyPrefsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(notifyPrefsProvider);
    final prefs = read.value;
    final spaces = prefs?.mutedSpaces.length ?? 0;
    final peers = prefs?.mutedPeers.length ?? 0;

    Future<void> set(String kind, bool on) async {
      try {
        await ref.read(notifyPrefsProvider.notifier).setKind(kind, on: on);
      } catch (e) {
        if (context.mounted) context.showMessage(context.l10n.couldNotSave2(errorText(e)));
      }
    }

    return SettingsRead(
      read: read,
      onRefresh: () => ref.refresh(notifyPrefsProvider.future),
      children: [
        SettingsGroup(
          caption: context.l10n.pushNotifications,
          footer: prefs == null
              ? null
              : spaces + peers == 0
              ? context.l10n.muteAChatOrRoomFrom
              : context.l10n.roomsAndChatsAreMutedUnmute(spaces, peers),
          children: prefs == null
              ? const [SettingsLoading()]
              : [
                  for (final (kind, label, about, icon) in _categories)
                    QuietSwitchTile(
                      icon: icon,
                      label: context.l10n.data(label),
                      subtitle: context.l10n.data(about),
                      value: !prefs.off.contains(kind),
                      onChanged: (on) => set(kind, on),
                    ),
                ],
        ),
      ],
    );
  }
}
