import 'package:flutter/material.dart';

import '../../design/tokens/app_text.dart';
import '../../design/tokens/design_palette.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../pet/pet_disc.dart';
import '../pet/pet_look.dart';
import '../../design/widgets/avatar_face.dart';
import '../../design/widgets/page_tiles.dart';
import '../../design/widgets/halo_avatar.dart';

export '../../design/widgets/avatar_face.dart';

/// Turns an avatar reference (a stored picture's id, its content path or a
/// web address) into the picture to show. The app points [resolve] at its
/// service once it has one, so any avatar can show its picture.
abstract final class Avatars {
  static ImageProvider? Function(String ref) resolve = (_) => null;

  /// The picture of [ref]; null when there is none.
  static ImageProvider? of(Object? ref) {
    final s = ref is String ? ref.trim() : '';
    // A creature's look is text, not a picture (see shared/pet/pet_look.dart).
    return s.isEmpty || isPetAvatar(s) ? null : resolve(s);
  }
}

class AppAvatar extends StatelessWidget {
  const AppAvatar(this.text,
      {super.key,
      required this.color,
      this.radius = 19,
      this.image,
      this.avatar,
      this.identity = '',
      this.agent = false});
  final String text;
  final Color color;
  final double radius;

  /// A picture shown over the initials; they stay while it loads or when it
  /// cannot be shown.
  final ImageProvider? image;

  /// An avatar reference whose picture is shown when [image] is not given.
  final String? avatar;

  /// Person account id or agent id — binds the ring gradient in local cache.
  final String identity;

  /// When true, [identity] is treated as an agent id.
  final bool agent;

  @override
  Widget build(BuildContext context) {
    final picture = decodedAt(context, image ?? Avatars.of(avatar), radius * 2);
    final ringId = agent
        ? HaloRingCache.agent(identity)
        : HaloRingCache.person(identity);
    final size = radius * 2;
    final corners = context.avatarBorderRadius(size);
    final creature = image == null ? parsePetLook(avatar) : null;
    final face = creature != null
        ? PetDisc(look: creature, size: size, borderRadius: corners)
        : context.flatDesign
        ? AvatarFace(
            size: size,
            borderRadius: corners,
            backgroundColor: Colors.transparent,
            foregroundImage: picture,
            child: LetterTile(text, size: size),
          )
        : AvatarFace(
            size: size,
            borderRadius: corners,
            backgroundColor: color.withValues(alpha: .18),
            foregroundImage: picture,
            child: Text(text,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w700, fontSize: AppText.small)),
          );
    return HaloRing(
      identity: ringId,
      accent: color,
      borderRadius: corners,
      child: face,
    );
  }
}

/// [fallback] (initials or an icon of [size]) with the picture of [avatar]
/// laid over it once it has loaded; the fallback stays when there is no
/// picture or it cannot be shown. [radius] rounds the picture's corners; when
/// omitted the active pack's avatar shape wins.
class AvatarPicture extends StatelessWidget {
  const AvatarPicture({
    super.key,
    required this.avatar,
    required this.size,
    required this.fallback,
    this.radius,
    this.borderRadius,
  });

  final String? avatar;
  final double size;
  final Widget fallback;

  /// Legacy literal corner radius. Prefer [borderRadius] / pack defaults.
  final double? radius;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final image = decodedAt(context, Avatars.of(avatar), size);
    final corners = borderRadius ??
        (radius != null
            ? BorderRadius.circular(radius!)
            : context.avatarBorderRadius(size));
    final creature = parsePetLook(avatar);
    if (creature != null) {
      return PetDisc(look: creature, size: size, borderRadius: corners);
    }
    if (image == null) {
      return SizedBox(
        width: size,
        height: size,
        child: ClipRRect(borderRadius: corners, child: fallback),
      );
    }
    final picture = Image(
      image: image,
      width: size,
      height: size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(fit: StackFit.expand, children: [
        ClipRRect(borderRadius: corners, child: fallback),
        ClipRRect(borderRadius: corners, child: picture),
      ]),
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
