import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/light.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_spacing.dart';
import 'glass_surface.dart';
import 'surface_box.dart';

/// A card with its content set in: quiet, [selected], or [lit]: the one thing its
/// page is about, lifted off it in the light of the accent. A page has at most
/// one lit card; when everything stands out, nothing does.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.corners,
    this.accent,
    this.selected = false,
    this.elevated = false,
    this.lit = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Of a [lit] card, when it is as large as a panel.
  final BorderRadius? corners;
  final Color? accent;
  final bool selected;

  /// It floats over the page.
  final bool elevated;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final style = context.style, stands = lit && !selected;
    final fill = ThemeChrome.cardFillColor(context, accent: accent, selected: selected);
    return SurfaceBox(
      color: fill,
      gradient: stands ? style.cardLight(fill, accent: accent) : null,
      shape: stands
          ? style.shapeOf(corners ?? ThemeChrome.cardCorners(context), side: style.cardEdge(accent: accent))
          : ThemeChrome.cardShape(context, accent: accent, selected: selected),
      shadows: elevated
          ? style.shadow(SurfaceProps.floatShadow)
          : stands
          ? style.cardGlow(accent: accent)
          : style.shadow(SurfaceProps.cardShadow),
      onTap: onTap,
      accent: accent,
      blurs: Scrollable.maybeOf(context) == null,
      child: OnCard(
        true,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
