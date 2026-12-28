import 'package:flutter/material.dart';

import '../../core/network/cached_image.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/tokens/app_icons.dart';
import '../../domain/models/bot.dart';
import '../../domain/models/chat_summary.dart';
import 'avatar.dart';
import 'bot_avatar.dart';

/// A chat's picture: the person or agent of a direct chat, or the room's
/// initial for a project room.
///
/// Agent directs use [BotAvatar] (the agent's creature, picture or initials).
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.chat, this.size = 48, this.agent, this.asSpace = false});

  final ChatSummary chat;

  /// Stands for the whole space the room is in, not for the room.
  final bool asSpace;
  final double size;

  /// The agent's own record when the list has it. A thread peer only carries
  /// the account id, so without this the list seeds a different face from the
  /// one in the open chat.
  final Bot? agent;

  @override
  Widget build(BuildContext context) {
    final peer = chat.peer;
    if (chat.isBuddy) {
      return AppAvatar(chat.title, size: size, icon: AppIcons.spark, identity: HaloRingCache.agent('buddy'));
    }
    if (chat.isBridged) {
      return AppAvatar(
        chat.title,
        size: size,
        image: chat.imageUrl.isEmpty ? null : cachedNetworkImage(chat.imageUrl, cacheWidth: (size * 3).round()),
        identity: HaloRingCache.person(chat.roomId),
      );
    }
    if (chat.direct && (peer?.isAgent ?? false)) return _agent(peer!);
    if (chat.direct) {
      return AppAvatar(
        peer?.displayName ?? '',
        size: size,
        avatar: peer?.avatar,
        identity: HaloRingCache.person(peer?.id ?? ''),
      );
    }
    final name = asSpace ? chat.spaceName : chat.roomName;
    return AppAvatar(name.isEmpty ? '#' : name, size: size, avatar: chat.spaceAvatar);
  }

  Widget _agent(ChatPeer peer) {
    String first(String? a, String b) => a == null || a.isEmpty ? b : a;
    return BotAvatar.fromFields(
      id: first(agent?.id, first(peer.botId, peer.id)),
      accountId: first(agent?.accountId, peer.id),
      name: first(agent?.name, peer.displayName),
      avatar: first(agent?.avatar, peer.avatar),
      size: size,
    );
  }
}
