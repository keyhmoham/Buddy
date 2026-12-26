import 'package:flutter/material.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/buddy_tokens.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/theme_roles.dart';
import '../../domain/models/bot.dart';
import 'avatar.dart';
import 'bot_avatar.dart';
import '../../domain/models/chat_summary.dart';
import '../../design/widgets/page_tiles.dart';
import '../../design/widgets/halo_avatar.dart';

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
    final kashi = ThemeChrome.isKashi(context);
    // Kashi: people and agents are round, rooms and spaces are tiles.
    final corners = kashi
        ? BorderRadius.circular(chat.direct ? radius : size * .3)
        : context.avatarBorderRadius(size);
    // Flat packs: a letter on one quiet tile, whoever it is.
    final flat = BuddyTokens.maybeOf(context)?.flatCards ?? false;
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
      final tone = _kashiTone(context, chat.roomId);
      return HaloRing(
        identity: HaloRingCache.person(chat.roomId),
        accent: scheme.secondary,
        borderRadius: corners,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          foregroundImage: picture,
          onImageError: picture == null ? null : (_, __) {},
          backgroundColor: flat ? Colors.transparent : Color.alphaBlend(tone.withValues(alpha: .16), scheme.surface),
          child: flat ? LetterTile(chat.title, size: size) : Text(
            _avatarInitial(chat.title),
            style: TextStyle(fontSize: radius * .8, fontWeight: FontWeight.w700, color: tone),
          ),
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
      // Kashi: initials on a per-person tint from the pack colours.
      final tone = kashi ? _kashiTone(context, peer?.id ?? name) : null;
      return HaloRing(
        identity: HaloRingCache.person(peer?.id ?? ''),
        accent: scheme.secondary,
        borderRadius: corners,
        child: AvatarFace(
          size: size,
          borderRadius: corners,
          foregroundImage: picture,
          onImageError: picture == null ? null : (_, __) {},
          backgroundColor: flat
              ? Colors.transparent
              : tone == null
              ? ThemeRoles.wellFill(context)
              : Color.alphaBlend(
                  tone.withValues(alpha: .16),
                  scheme.surface,
                ),
          child: flat ? LetterTile(name, size: size) : Text(
            _avatarInitial(name),
            style: TextStyle(
              fontSize: radius * .8,
              fontWeight: FontWeight.w700,
              color: tone ?? ThemeRoles.wellInk(context),
            ),
          ),
        ),
      );
    }
    final name = asSpace ? chat.spaceName : chat.roomName;
    final label = name.isEmpty ? '#' : name;
    final room = flat ? LetterTile(label, size: size) : AvatarFace(
      size: size,
      borderRadius: corners,
      backgroundColor: ThemeRoles.wellFill(context),
      child: Text(_avatarInitial(label, fallback: '#'),
          style: TextStyle(
              fontSize: radius * .8,
              fontWeight: FontWeight.w700,
              color: ThemeRoles.wellInk(context))),
    );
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

/// A stable Kashi tone for [identity]: lapis, firoozeh, saffron or anar.
Color _kashiTone(BuildContext context, String identity) {
  final scheme = Theme.of(context).colorScheme;
  final tones = [
    scheme.primary,
    AppColors.successOf(context),
    AppColors.warningOf(context),
    AppColors.dangerOf(context),
  ];
  var h = 0;
  for (final c in identity.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return tones[h % tones.length];
}

/// First grapheme for avatar initials; never throws on empty / odd unicode.
String _avatarInitial(String name, {String fallback = '?'}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return fallback;
  final chars = trimmed.characters;
  if (chars.isEmpty) return fallback;
  return chars.first.toUpperCase();
}
