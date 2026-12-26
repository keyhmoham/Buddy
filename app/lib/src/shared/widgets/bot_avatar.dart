import 'package:flutter/material.dart';

import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/halo_avatar.dart';
import '../../domain/models/bot.dart';
import '../pet/pet.dart';
import '../pet/pet_disc.dart';
import '../pet/pet_look.dart';
import 'avatar.dart';

/// Turn a name into up to two initials (the Expo client's `initialsOf`).
String initialsOf(String? name) {
  final clean = (name ?? '').trim();
  if (clean.isEmpty) return '•';
  final parts = clean.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.length == 1) {
    return String.fromCharCodes(parts.first.runes.take(2)).toUpperCase();
  }
  return (String.fromCharCode(parts.first.runes.first) +
          String.fromCharCode(parts.last.runes.first))
      .toUpperCase();
}

/// Unified bot mark used across the app, drawn as the Expo client draws it.
///
/// Agents: the creature someone made (its look is kept in the avatar field as
/// `pet:v1:…`, see shared/pet/pet_look.dart) on a soft disc in its colour;
/// else the picture they uploaded; else initials. Apps/tools: [AvatarPicture]
/// of their uploaded avatar, with a rounded icon fallback.
class BotAvatar extends StatelessWidget {
  const BotAvatar({
    super.key,
    required this.bot,
    this.radius = 20,
    this.mood = PetMood.idle,
    this.animated,
    this.ring = true,
  });

  final Bot bot;
  final double radius;

  /// How a creature feels; it moves as the mood says (when it is alive).
  final PetMood mood;

  /// Alive or still; a creature is alive from 88 px up when omitted.
  final bool? animated;

  /// Draws the bound sweep ring around it.
  final bool ring;

  /// Convenience when only ids / avatar / kind are known (search hits, etc.).
  factory BotAvatar.fromFields({
    Key? key,
    required String id,
    String accountId = '',
    required String name,
    String kind = 'agent',
    String avatar = '',
    double radius = 20,
  }) => BotAvatar(
    key: key,
    bot: Bot(
      id: id,
      ownerId: '',
      accountId: accountId,
      name: name,
      kind: kind,
      vmType: '',
      status: '',
      avatar: avatar,
    ),
    radius: radius,
  );

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final scheme = Theme.of(context).colorScheme;
    final corners = context.avatarBorderRadius(size);
    final Widget mark;
    final look = bot.isAgent ? parsePetLook(bot.avatar) : null;
    if (look != null) {
      mark = PetDisc(
        look: look,
        size: size,
        borderRadius: corners,
        mood: mood,
        animated: animated,
        semanticLabel: bot.name,
      );
    } else if (bot.isAgent) {
      // A small chip has room for one letter only; from there up, two.
      final small = size < 28;
      final initials = initialsOf(bot.name);
      mark = AvatarFace(
        size: size,
        borderRadius: corners,
        backgroundColor: scheme.primaryContainer,
        foregroundImage: Avatars.of(bot.avatar),
        child: Text(
          small ? String.fromCharCode(initials.runes.first) : initials,
          maxLines: 1,
          style: TextStyle(
            fontWeight: context.weight(700),
            fontSize: small
                ? (size * .5).roundToDouble()
                : (size * .36).roundToDouble().clamp(11, double.infinity),
            color: scheme.onPrimaryContainer,
          ),
        ),
      );
    } else {
      mark = AvatarFace(
        size: size,
        borderRadius: corners,
        backgroundColor: scheme.primary.withValues(alpha: .14),
        foregroundImage: Avatars.of(bot.avatar),
        child: Icon(
          AppIcons.puzzle,
          size: radius * .95,
          color: scheme.primary,
        ),
      );
    }
    if (!ring) return mark;
    final id = bot.id.isNotEmpty ? bot.id : bot.accountId;
    return HaloRing(
      identity: HaloRingCache.agent(id),
      accent: bot.isAgent ? scheme.tertiary : scheme.primary,
      borderRadius: corners,
      child: mark,
    );
  }
}
