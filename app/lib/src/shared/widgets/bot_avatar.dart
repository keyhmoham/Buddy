import 'package:flutter/material.dart';

import '../../design/theme/halo_ring_cache.dart';
import '../../design/tokens/app_icons.dart';
import '../../domain/models/bot.dart';
import '../pet/pet.dart';
import '../pet/pet_look.dart';
import 'avatar.dart';

/// The avatar of an agent or an app.
class BotAvatar extends StatelessWidget {
  const BotAvatar({super.key, required this.bot, this.size = 40, this.mood = PetMood.idle, this.animated});

  final Bot bot;
  final double size;

  /// How a creature feels; it moves as the mood says (when it is alive).
  final PetMood mood;

  /// Alive or still; a creature is alive from 88 px up when omitted.
  final bool? animated;

  /// Convenience when only ids / avatar / kind are known (search hits, etc.).
  factory BotAvatar.fromFields({
    Key? key,
    required String id,
    String accountId = '',
    required String name,
    String kind = 'agent',
    String avatar = '',
    double size = 40,
  }) => BotAvatar(
    key: key,
    bot: Bot(id: id, ownerId: '', accountId: accountId, name: name, kind: kind, vmType: '', status: '', avatar: avatar),
    size: size,
  );

  /// The one place that decides an agent's creature when none is stored. The
  /// same agent is known by a bot id on one screen, an account id on another and
  /// only by name in a search hit, so only the name is common to all of them.
  String get _fallback => agentFallbackAvatar(bot.name);

  @override
  Widget build(BuildContext context) => AppAvatar(
    bot.name,
    size: size,
    // An app has a picture or a sign, never a creature. An agent that has no
    // avatar yet wears a creature of its own, the same everywhere.
    avatar: bot.isAgent
        ? (bot.avatar.trim().isEmpty ? _fallback : bot.avatar)
        : (!isPetAvatar(bot.avatar) ? bot.avatar : ''),
    icon: bot.isAgent ? null : AppIcons.puzzle,
    letters: 2,
    identity: HaloRingCache.agent(bot.id.isNotEmpty ? bot.id : bot.accountId),
    mood: mood,
    animated: animated,
  );
}

/// The creature an agent without a stored avatar wears, from its [name] alone
/// (case and outer spaces ignored): every screen shows the same one.
String agentFallbackAvatar(String name) {
  final seed = name.trim().toLowerCase();
  return seed.isEmpty ? '' : petLookFor(seed).encoded;
}
