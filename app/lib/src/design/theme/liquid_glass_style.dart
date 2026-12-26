import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../tokens/buddy_tokens.dart';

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
    required this.line,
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

  /// A flat 1px edge for surfaces that cannot paint the gradient rim
  /// (text fields, chips, menus, bubbles — anything drawn by a Material
  /// theme or a `BoxDecoration`): the rim's colour at the strength it has
  /// along the lit edge.
  final Color line;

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
  static LiquidGlassStyle of(BuildContext context, {bool thick = false}) =>
      resolve(
        Theme.of(context).colorScheme,
        BuddyTokens.maybeOf(context),
        thick: thick,
      );

  /// Same as [of] without a [BuildContext], for building [ThemeData].
  static LiquidGlassStyle resolve(
    ColorScheme scheme,
    BuddyTokens? tokens, {
    bool thick = false,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    if (!thick && (tokens?.flatCards ?? false)) {
      final fill = dark ? scheme.surfaceContainerHigh : Colors.white;
      const none = Colors.transparent;
      return LiquidGlassStyle(
        top: fill,
        bottom: fill,
        rim: none,
        glint: none,
        line: none,
        sigma: tokens!.blurSigma,
        saturation: 1,
      );
    }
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
        line: Colors.white.withValues(alpha: .11),
        sigma: tokens?.blurSigma ?? 18,
        saturation: 1.35,
      );
    }
    return LiquidGlassStyle(
      top: Colors.white.withValues(alpha: topA),
      bottom: Colors.white.withValues(alpha: bottomA),
      rim: Colors.white.withValues(alpha: .95),
      glint: Colors.white.withValues(alpha: .55),
      line: Colors.white.withValues(alpha: .90),
      sigma: tokens?.blurSigma ?? 16,
      saturation: 1.6,
    );
  }

  /// Translucent glass in an accent colour, for filled controls (buttons,
  /// FABs, the filled Wallet card) whose text is [ink].
  ///
  /// A see-through fill lets the page lighten the colour, which weakens the
  /// ink on it. So the colour is nudged away from the ink (darker under
  /// light ink, lighter under dark ink) until the ink reaches [minContrast]
  /// against the worst case: the fill's most transparent edge over [page].
  /// [flat] keeps [base] as it is, with no light on it.
  /// If a mid-tone ink still cannot, the better of white and black is used.
  static AccentGlass accent({
    required Color base,
    required Color ink,
    required Color page,
    required Brightness brightness,
    double minContrast = 4.5,
    bool flat = false,
  }) {
    if (flat) {
      return AccentGlass(
        top: base,
        bottom: base,
        ink: ink,
        sheen: Colors.transparent,
        rim: Colors.transparent,
      );
    }
    final dark = brightness == Brightness.dark;
    final topA = dark ? .88 : .90;
    final bottomA = dark ? .72 : .78;
    Color over(Color c) => Color.alphaBlend(c.withValues(alpha: bottomA), page);
    final away = ink.computeLuminance() > .5 ? Colors.black : Colors.white;
    var c = base.withValues(alpha: 1);
    for (var i = 0; i < 12; i++) {
      if (_contrast(ink, over(c)) >= minContrast) break;
      c = Color.lerp(c, away, .08)!;
    }
    final seen = over(c);
    var text = ink;
    if (_contrast(text, seen) < minContrast) {
      text = _contrast(Colors.white, seen) >= _contrast(Colors.black, seen)
          ? Colors.white
          : Colors.black;
    }
    return AccentGlass(
      top: c.withValues(alpha: topA),
      bottom: c.withValues(alpha: bottomA),
      ink: text,
      sheen: Colors.white.withValues(alpha: dark ? .12 : .22),
      rim: Colors.white.withValues(alpha: dark ? .38 : .70),
    );
  }

  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
    return (hi + .05) / (lo + .05);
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

/// A translucent accent glass colour pair plus the ink that stays readable
/// on it (see [LiquidGlassStyle.accent]).
@immutable
class AccentGlass {
  const AccentGlass({
    required this.top,
    required this.bottom,
    required this.ink,
    required this.sheen,
    required this.rim,
  });

  final Color top;
  final Color bottom;

  /// Text / icon colour that reaches contrast on [bottom] over the page.
  final Color ink;

  /// Highlight laid over the top half, and the rim stroke colour.
  final Color sheen;
  final Color rim;

  /// One colour for Material fills, which cannot take a gradient; the glass
  /// layer on top adds the gradient and sheen.
  Color get mid => Color.lerp(top, bottom, .5)!;
}
