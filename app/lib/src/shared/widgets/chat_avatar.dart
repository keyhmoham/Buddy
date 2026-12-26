import 'package:flutter/material.dart';

import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/halo_avatar.dart';
import '../../design/widgets/page_tiles.dart';
import '../../domain/models/bot.dart';
import '../../domain/models/chat_summary.dart';
import 'avatar.dart';
import 'bot_avatar.dart';

/// A chat's picture: the person or agent of a direct chat, or the room's
/// initial for a project room.
///
/// Agent directs use [BotAvatar] (the agent's creature, picture or initials).
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.chat,
    this.radius = 24,
    this.agent,
    this.asSpace = false,
  });

  final ChatSummary chat;

  /// Stands for the whole space the room is in, not for the room.
  final bool asSpace;
  final double radius;

  /// The agent's own record when the list has it. A thread peer only carries
  /// the account id, so without this the list seeds a different face from the
  /// one in the open chat.
  final Bot? agent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final peer = chat.peer;
    final size = radius * 2;
    final corners = context.avatarBorderRadius(size);
    if (chat.isBuddy) {
      return HaloRing(
        identity: HaloRingCache.agent('buddy'),
        accent: scheme.primary,
        borderRadius: corners,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          backgroundColor: scheme.primary,
          child: Icon(AppIcons.spark,
              size: radius, color: scheme.onPrimary),
        ),
      );
    }
    if (chat.isBridged) {
      // A chat on another messenger: its own picture, or its initial on a tint.
      final picture = chat.imageUrl.isEmpty ? null : NetworkImage(chat.imageUrl);
      return HaloRing(
        identity: HaloRingCache.person(chat.roomId),
        accent: scheme.secondary,
        borderRadius: corners,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          foregroundImage: picture,
          onImageError: picture == null ? null : (_, __) {},
          backgroundColor: Colors.transparent,
          child: LetterTile(chat.title, size: size),
        ),
      );
    }
    if (chat.direct) {
      if (peer?.isAgent ?? false) {
        final person = peer!;
        final known = agent;
        final agentId = (known != null && known.id.isNotEmpty)
            ? known.id
            : (person.botId.isNotEmpty ? person.botId : person.id);
        final picture = (known != null && known.avatar.isNotEmpty)
            ? known.avatar
            : person.avatar;
        // BotAvatar already draws the bound sweep ring.
        return BotAvatar(
          bot: Bot(
            id: agentId,
            ownerId: known?.ownerId ?? '',
            accountId: known?.accountId.isNotEmpty == true
                ? known!.accountId
                : person.id,
            name: known?.name.isNotEmpty == true
                ? known!.name
                : person.displayName,
            kind: 'agent',
            vmType: known?.vmType ?? '',
            status: known?.status ?? '',
            avatar: picture,
          ),
          radius: radius,
        );
      }
      final name = peer?.displayName.replaceFirst('@', '') ?? '';
      final picture = Avatars.of(peer?.avatar);
      return HaloRing(
        identity: HaloRingCache.person(peer?.id ?? ''),
        accent: scheme.secondary,
        borderRadius: corners,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          foregroundImage: picture,
          onImageError: picture == null ? null : (_, __) {},
          backgroundColor: Colors.transparent,
          child: LetterTile(name, size: size),
        ),
      );
    }
    final name = asSpace ? chat.spaceName : chat.roomName;
    final label = name.isEmpty ? '#' : name;
    final room = LetterTile(label, size: size);
    return HaloRing(
      accent: scheme.primary,
      borderRadius: corners,
      child: AvatarPicture(
        avatar: chat.spaceAvatar,
        size: size,
        borderRadius: corners,
        fallback: room,
      ),
    );
  }
}
