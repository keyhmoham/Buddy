import 'package:flutter/material.dart';

import '../theme/theme_chrome.dart';
import '../tokens/app_colors.dart';

/// Buddy UI primitives — quiet structure first.
///
/// Everyday pages use flat tinted surfaces, tonal icon wells, and type for
/// hierarchy. Signature atmospheres (workspace switcher portals, auth glow,
/// You-tab stages) opt into [wash] / [SkyAtmospherePainter] deliberately —
/// they are not the default for every card.

/// Soft dual/triple-orb wash — primary, cyan, tertiary. Safe under glass:
/// never wrap this (or its host frost) in [Opacity].
class SkyAtmospherePainter extends CustomPainter {
  const SkyAtmospherePainter({
    required this.primary,
    required this.tertiary,
    this.cyan = AppColors.cyan,
    this.dark = true,
  });

  /// Convenience from a [ColorScheme] (+ optional pack cyan).
  factory SkyAtmospherePainter.of(ColorScheme scheme, {Color? cyan}) =>
      SkyAtmospherePainter(
        primary: scheme.primary,
        tertiary: scheme.tertiary,
        cyan: cyan ?? scheme.secondary,
        dark: scheme.brightness == Brightness.dark,
      );

  final Color primary;
  final Color tertiary;
  final Color cyan;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final a = dark ? .22 : .14;
    final b = dark ? .14 : .09;
    void orb(Offset c, double r, Color color, double alpha) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    orb(Offset(size.width * .12, size.height * .08), size.width * .42,
        primary, a);
    orb(Offset(size.width * .92, size.height * .18), size.width * .34, cyan, b);
    orb(Offset(size.width * .55, size.height * .95), size.width * .4, tertiary,
        b * .85);
    // Soft crown glow so pages without a top sheet still feel lit.
    orb(Offset(size.width * .5, -size.width * .08), size.width * .38, primary,
        a * .7);
  }

  @override
  bool shouldRepaint(covariant SkyAtmospherePainter old) =>
      old.primary != primary ||
      old.tertiary != tertiary ||
      old.cyan != cyan ||
      old.dark != dark;
}

/// Full-bleed atmospheric backdrop. Put content in [child]; the wash is
/// non-interactive.
class SkyBackdrop extends StatelessWidget {
  const SkyBackdrop({super.key, required this.child, this.absorb = true});

  final Widget child;

  /// When true, paints [scaffoldBackgroundColor] under the orbs so pages
  /// that use a transparent [Material] still have a base.
  final bool absorb;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wash = ThemeChrome.paintsAtmosphere(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (absorb)
          ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        if (wash)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: SkyAtmospherePainter.of(scheme)),
            ),
          ),
        child,
      ],
    );
  }
}
