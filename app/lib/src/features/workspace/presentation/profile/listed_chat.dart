import 'package:flutter/widgets.dart';

import '../../../../data/services/buddy_service.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';

/// The reader's own chat with whom the profile is of, as their list of chats
/// has it: whether it is muted and pinned. Null when there is none.
mixin ListedChat on ProfileModel {
  BuddyService get service;
  ChatSummary? _listed;

  Future<void> readListed(
    Future<List<ChatSummary>> Function() list,
    bool Function(ChatSummary chat) test,
  ) => readAlso(() async => _listed = (await list()).where(test).firstOrNull);

  List<ProfileCommand> muteCommands(BuildContext context) {
    final chat = _listed;
    if (chat == null) return const [];
    return [
      ProfileCommands.mute(
        context,
        muted: chat.muted,
        onTap: () => context.change(this, () async {
          await service.setMuted(chat, !chat.muted);
          _listed = chat.copyWith(muted: !chat.muted);
          return null;
        }),
      ),
    ];
  }

  List<ProfileCommand> pinCommands(BuildContext context) {
    final chat = _listed;
    if (chat == null) return const [];
    return [
      ProfileCommands.pin(
        context,
        pinned: chat.pinned,
        onTap: () => context.change(this, () async {
          await service.setPinned(chat, !chat.pinned);
          _listed = chat.copyWith(
            clearPin: chat.pinned,
            pinnedAt: chat.pinned ? null : DateTime.now(),
          );
          return null;
        }),
      ),
    ];
  }
}
