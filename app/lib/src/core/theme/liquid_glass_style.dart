import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'buddy_tokens.dart';

/// The numbers behind the "liquid glass" material, derived from the active
/// theme so light / dark and every pack's alphas and blur follow the tokens.
///
/// Liquid glass is four cheap layers (see `LiquidGlass`): a translucent fill
/// that is a little denser at the top, a specular rim that catches light on
/// the upper-left edge, and — only on surfaces that float above moving
/// content — a backdrop blur with a saturation lift.
@immutable
class LiquidGlassStyle {
  const LiquidGlassStyle({
    required this.top,
    required this.bottom,
    required this.rim,
    required this.glint,
    required this.sigma,
    required this.saturation,
  });

  /// Fill at the top edge / bottom edge of the surface.
  final Color top;
  final Color bottom;

  /// Specular rim on the lit (upper-left) edge, and its faint counterpart on
  /// the opposite edge.
  final Color rim;
  final Color glint;

  /// Backdrop blur and saturation lift for floating surfaces.
  final double sigma;
  final double saturation;

  /// Single colour for flat call sites that cannot paint a gradient.
  Color get mid => Color.lerp(top, bottom, .5)!;

  /// Whether the active pack asks for liquid glass. Off for unthemed
  /// previews, and when the platform asks for high contrast (glass is a
  /// transparency effect; users who asked for contrast get solid surfaces).
  static bool enabled(BuildContext context) {
    final tokens = BuddyTokens.maybeOf(context);
    if (tokens == null || !tokens.liquidGlass) return false;
    return !(MediaQuery.maybeOf(context)?.highContrast ?? false);
  }

  /// [thick] is modal chrome (sheets, dialogs, floating panels): denser, so
  /// text over a busy backdrop stays legible.
  static LiquidGlassStyle of(BuildContext context, {bool thick = false}) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final dark = scheme.brightness == Brightness.dark;
    final a = ((thick ? tokens?.overlayAlpha : tokens?.cardAlpha) ?? .9) *
        (thick ? 1.0 : .85);
    final drop = thick ? .1 : .18;
    final topA = a.clamp(0.0, 1.0);
    final bottomA = (a - drop).clamp(0.0, 1.0);
    if (dark) {
      final base = scheme.surfaceContainerHigh;
      return LiquidGlassStyle(
        top: Color.alphaBlend(
          Colors.white.withValues(alpha: .07),
          base,
        ).withValues(alpha: topA),
        bottom: base.withValues(alpha: bottomA),
        rim: Colors.white.withValues(alpha: .30),
        glint: Colors.white.withValues(alpha: .10),
        sigma: tokens?.blurSigma ?? 18,
        saturation: 1.35,
      );
    }
    return LiquidGlassStyle(
      top: Colors.white.withValues(alpha: topA),
      bottom: Colors.white.withValues(alpha: bottomA),
      rim: Colors.white.withValues(alpha: .95),
      glint: Colors.white.withValues(alpha: .55),
      sigma: tokens?.blurSigma ?? 16,
      saturation: 1.6,
    );
  }

  /// What a floating surface does to the pixels behind it: blur, then lift
  /// their saturation so colour behind the glass stays vivid, not muddy.
  ui.ImageFilter get backdropFilter => ui.ImageFilter.compose(
        outer: ColorFilter.matrix(_saturate(saturation)),
        inner: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
      );

  static List<double> _saturate(double s) {
    const r = .2126, g = .7152, b = .0722; // Rec. 709 luma
    final i = 1 - s;
    return [
      i * r + s, i * g, i * b, 0, 0, //
      i * r, i * g + s, i * b, 0, 0,
      i * r, i * g, i * b + s, 0, 0,
      0, 0, 0, 1, 0,
    ];
  }
}
