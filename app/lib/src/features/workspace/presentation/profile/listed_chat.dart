import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/repositories/chats.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';

/// What a profile offers about the reader's own chat with whom it is of: the
/// one chat [id] of their list, so what is done here shows there. Nothing when
/// they have none.
({List<ProfileCommand> mute, List<ProfileCommand> pin}) listedChatCommands(
  BuildContext context,
  WidgetRef ref,
  ProfileModel model,
  String id,
) {
  final chat = ref.read(chatsProvider).of(id);
  if (chat == null) return (mute: const [], pin: const []);
  final chats = ref.read(chatsProvider.notifier);
  return (
    mute: [
      ProfileCommands.mute(
        context,
        muted: chat.muted,
        onTap: () => context.change(model, () => chats.mute(chat, muted: !chat.muted)),
      ),
    ],
    pin: [
      ProfileCommands.pin(
        context,
        pinned: chat.pinned,
        onTap: () => context.change(model, () => chats.pin(chat, pinned: !chat.pinned)),
      ),
    ],
  );
}
