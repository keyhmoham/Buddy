import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tokens/buddy_tokens.dart';
import '../theme/halo_ring_cache.dart';
import '../theme/theme_chrome.dart';
import '../customization/theme_pack.dart';
import '../tokens/theme_roles.dart';
import 'avatar_face.dart';

/// Sweep-gradient **ring** around an avatar — stroke only, never a filled
/// disc behind the picture. Applied by shared avatar widgets app-wide.
///
/// Pass [identity] (from [HaloRingCache.person] / [HaloRingCache.agent]) so
/// the same person or agent always gets the same bound colors from the
/// device cache. Without it, [accent] builds a one-off theme-tinted sweep.
class HaloRing extends StatelessWidget {
  const HaloRing({
    super.key,
    required this.child,
    this.identity = '',
    this.accent,
    this.pad = 2.2,
    this.borderRadius,
  });

  final Widget child;

  /// Stable person/agent key; empty uses [accent] instead of the cache.
  final String identity;

  final Color? accent;

  /// Ring stroke width (and inset around [child]).
  final double pad;

  /// When set (or derived from the pack), the halo follows avatar corners
  /// instead of always painting a circle.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    // Unified packs: one halo accent (alpha variants only). Legacy multi-hue
    // identity rings stay only when the pack opts out of unified colouring.
    final tokens = BuddyTokens.maybeOf(context);
    // Paper is flat print: no sweep, and no leftover stroke that still reads
    // as a ring. Cached packs may still say halo_style "ring".
    if (ThemeChrome.isFlat(context) || tokens?.haloStyle == 'none') return child;
    final haloAccent = accent ??
        ThemeRoles.partAccent(context, ThemePartId.halo);
    final haloSecondary =
        ThemeRoles.partSecondary(context, ThemePartId.halo);
    final halo = tokens?.haloStyle ?? 'ring';
    final solid = halo == 'solid' || halo == 'flat';
    final colors = solid
        ? const <Color>[]
        : (tokens != null &&
                !tokens.unifiedAccent &&
                identity.trim().isNotEmpty)
            ? HaloRingCache.colorsFor(identity)
            : _accentSweep(haloAccent, haloSecondary);
    final corners = borderRadius ?? context.avatarBorderRadius(48);
    final scheme = Theme.of(context).colorScheme;
    // The pack scales every ring (Sky draws fine lines). The slot around the
    // avatar stays [pad] wide so layouts do not move; a thinner ring is drawn
    // flush against the picture, in the outer edge of that slot.
    final scale = tokens?.haloScale ?? 1;
    final stroke =
        solid ? 1.25 : (scale == 1 ? pad : math.min(pad, math.max(1.0, pad * scale)));
    return CustomPaint(
      painter: _HaloRingPainter(
        colors: colors,
        solidColor: solid ? scheme.outline : null,
        stroke: stroke,
        inset: solid ? null : pad - stroke / 2,
        borderRadius: corners,
      ),
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: child,
      ),
    );
  }

  static List<Color> _accentSweep(Color accent, Color cyan) => [
        accent,
        accent.withValues(alpha: .22),
        cyan.withValues(alpha: .75),
        accent,
      ];
}

class _HaloRingPainter extends CustomPainter {
  const _HaloRingPainter({
    required this.colors,
    required this.stroke,
    required this.borderRadius,
    this.solidColor,
    this.inset,
  });
  final List<Color> colors;
  final double stroke;

  /// Distance from the edge to the ring's centre line; defaults to half the
  /// stroke (ring on the edge). Larger values leave a transparent margin
  /// outside the ring.
  final double? inset;
  final BorderRadius borderRadius;

  /// Flat hairline. When set, the sweep gradient is not painted.
  final Color? solidColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (solidColor == null && colors.isEmpty) return;
    if (size.shortestSide <= stroke) return;
    final inset = this.inset ?? stroke / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    if (rect.width <= 0 || rect.height <= 0) return;
    final circular = borderRadius.topLeft.x >= rect.shortestSide / 2 - 0.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..isAntiAlias = true;
    if (solidColor != null) {
      paint.color = solidColor!;
    } else {
      paint.shader = SweepGradient(colors: colors).createShader(rect);
    }
    if (circular) {
      canvas.drawCircle(rect.center, rect.shortestSide / 2, paint);
    } else {
      final rrect = borderRadius.toRRect(rect);
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HaloRingPainter old) =>
      old.stroke != stroke ||
      old.inset != inset ||
      old.borderRadius != borderRadius ||
      old.solidColor != solidColor ||
      !_sameColors(old.colors, colors);

  static bool _sameColors(List<Color> a, List<Color> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Sweep-gradient halo around an avatar or icon glyph.
class HaloAvatar extends StatelessWidget {
  const HaloAvatar({
    super.key,
    this.radius = 22,
    this.accent,
    this.identity = '',
    this.foregroundImage,
    this.child,
    this.icon,
  });

  final double radius;
  final Color? accent;

  /// Person/agent cache key (already prefixed via [HaloRingCache]).
  final String identity;
  final ImageProvider? foregroundImage;

  /// When set, used as the circle's label (initials). Prefer [HaloRing] when
  /// wrapping an existing avatar widget such as [AvatarEditor].
  final Widget? child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accentColor = accent ?? scheme.primary;
    final size = radius * 2;
    final corners = context.avatarBorderRadius(size);
    return HaloRing(
      identity: identity,
      accent: accentColor,
      borderRadius: corners,
      child: AvatarFace(
        size: size,
        borderRadius: corners,
        backgroundColor: scheme.surface,
        foregroundImage: foregroundImage,
        child: child ??
            (icon == null
                ? null
                : Icon(icon, color: accentColor, size: radius)),
      ),
    );
  }
}
