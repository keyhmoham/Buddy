import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/avatar_colors.dart';
import '../../design/widgets/avatar_face.dart';
import '../../design/widgets/halo_ring.dart';
import '../../design/widgets/letter_tile.dart';
import '../../design/widgets/page_metrics.dart';
import '../pet/pet.dart' show PetMood;
import '../pet/pet_disc.dart';
import '../pet/pet_look.dart';

/// Turns an avatar reference (a stored picture's id, its content path or a
/// web address) into the picture to show; null when there is none.
final pictureProvider = Provider<ImageProvider? Function(String? avatar)>((ref) {
  final service = ref.watch(buddyServiceProvider);
  // A creature's look is text, not a picture (see shared/pet/pet_look.dart).
  return (avatar) => avatar == null || avatar.trim().isEmpty || isPetAvatar(avatar.trim()) ? null : service.avatarImage(avatar);
});

/// The picture of a person, an agent, a chat, a group or a space, wherever it
/// is shown: the creature someone made for it, else its picture, else its
/// letter on its own colours.
///
/// Every avatar of the app is this one, so a theme changes all of them.
class AppAvatar extends ConsumerWidget {
  const AppAvatar(
    this.name, {
    super.key,
    this.size,
    this.image,
    this.avatar,
    this.icon,
    this.letters = 1,
    this.identity = '',
    this.mood = PetMood.idle,
    this.animated,
  });

  final String name;

  /// As large as the pictures of rows when null.
  final double? size;

  /// The picture. The letter stays while it loads or when it cannot be shown.
  final ImageProvider? image;

  /// A reference to the picture, or the look of a creature, when there is no
  /// [image].
  final String? avatar;

  /// Instead of the letter, for what has no name of its own.
  final IconData? icon;

  /// How many letters stand for the name when there is room.
  final int letters;

  /// Whose ring it wears, from [HaloRingCache.person] or [HaloRingCache.agent],
  /// in a theme with rings.
  final String identity;

  /// How a creature feels, and whether it moves; from 88 on it does.
  final PetMood mood;
  final bool? animated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = this.size ?? context.metrics.avatar;
    final corners = context.avatarBorderRadius(size);
    final creature = image == null ? parsePetLook(avatar) : null;
    final colours = AvatarColors.of(name);
    return HaloRing(
      identity: identity,
      accent: colours.$1,
      borderRadius: corners,
      child: creature != null
          ? PetDisc(
              look: creature,
              size: size,
              borderRadius: corners,
              mood: mood,
              animated: animated,
              semanticLabel: name,
            )
          : AvatarFace(
              size: size,
              borderRadius: corners,
              foregroundImage: decodedAt(
                context,
                image ?? ref.watch(pictureProvider)(avatar),
                size,
              ),
              child: LetterTile(name, size: size, letters: letters, icon: icon),
            ),
    );
  }
}

/// [provider] decoded no larger than it is drawn ([logical] pixels at this screen's density, never under 64), instead of at
/// the picture's own size: a chat list of 1000-px profile photos would otherwise keep every one decoded in the image cache.
/// A provider that is already resized, or null, is returned as it is.
ImageProvider? decodedAt(BuildContext context, ImageProvider? provider, double logical) {
  if (provider == null || provider is ResizeImage) return provider;
  final px = (logical * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(64, 1024);
  return ResizeImage(provider, width: px, policy: ResizeImagePolicy.fit);
}
