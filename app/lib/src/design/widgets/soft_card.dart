import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_spacing.dart';
import 'glass_surface.dart';
import 'surface_box.dart';

/// A card with its content set in: quiet, or with a breath of its accent when
/// it is [wash]ed or [selected].
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.accent,
    this.selected = false,
    this.elevated = false,
    this.wash = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final bool selected;

  /// It floats over the page.
  final bool elevated;
  final bool wash;

  @override
  Widget build(BuildContext context) => SurfaceBox(
    color: ThemeChrome.cardFillColor(context, accent: accent, selected: selected, wash: wash),
    shape: ThemeChrome.cardShape(context, accent: accent, selected: selected),
    shadows: context.style.shadow(elevated ? SurfaceProps.floatShadow : SurfaceProps.cardShadow),
    onTap: onTap,
    accent: accent,
    blurs: Scrollable.maybeOf(context) == null,
    child: OnCard(
      true,
      child: Padding(padding: padding, child: child),
    ),
  );
}
