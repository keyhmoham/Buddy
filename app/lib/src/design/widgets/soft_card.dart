import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_surfaces.dart';
import '../tokens/buddy_tokens.dart';
import '../theme/control_look.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/theme_chrome.dart';
import 'liquid_glass.dart';

/// Quiet (default) or restrained accent fill for cards.
///
/// Default is flat [AppSurfaces.card] + hairline. Pass [wash] for a light
/// single-accent tint (You-tab stages, selected portals) — not a multi-stop
/// cinematic gradient.
BoxDecoration softSurfaceDecoration(
  ColorScheme scheme, {
  Color? accent,
  Color? secondary,
  double radius = AppShape.inner,
  bool selected = false,
  bool elevated = false,
  bool shadow = true,
  bool wash = false,
  BuddyTokens? tokens,
  BorderRadius? borderRadius,
  BuildContext? context,
}) {
  final ink = accent ?? scheme.primary;
  if (context != null) {
    final deco = ThemeChrome.cardDecoration(
      context,
      accent: ink,
      selected: selected,
      elevated: elevated,
      wash: wash,
      radiusOverride: radius,
      borderRadius: borderRadius,
    );
    if (!shadow) {
      return BoxDecoration(
        color: deco.color,
        borderRadius: deco.borderRadius,
        border: deco.border,
      );
    }
    return deco;
  }
  final cardFill = AppSurfaces.card(scheme, tokens: tokens);
  final Color fill;
  if (selected) {
    fill = ink.withValues(alpha: .14);
  } else if (wash) {
    fill = Color.alphaBlend(
      ink.withValues(alpha: .08),
      cardFill,
    );
  } else {
    fill = cardFill;
  }
  final card = tokens?.control('card');
  final shadows = tokens?.language.shadow.resolve(scheme, accent: ink);
  final borderW = selected
      ? math.max(card?.borderWidth ?? 1, 1.4)
      : (card?.borderWidth ?? 1);
  return BoxDecoration(
    color: fill,
    borderRadius: borderRadius ??
        card?.borderRadius ??
        BorderRadius.circular(radius),
    border: borderW > 0
        ? Border.all(
            color: selected
                ? ink.withValues(alpha: .55)
                : AppSurfaces.cardBorder(scheme).withValues(
                    alpha: card != null && card.borderWidth > 0
                        ? card.borderAlpha
                        : 1),
            width: borderW,
          )
        : null,
    boxShadow: !shadow ||
            (!elevated && !selected && (card == null || card.elevation <= 0))
        ? null
        : (shadows ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: elevated ? .08 : .05),
                blurRadius: elevated ? 16 : 10,
                offset: const Offset(0, 4),
              ),
            ]),
  );
}

/// Quiet in-page card. Flat by default; [wash] opts into a light accent tint
/// for signature moments. Corner orbs are off unless [showOrb] is set.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.accent,
    this.secondary,
    this.selected = false,
    this.elevated = false,
    this.radius = AppShape.inner,
    this.showOrb = false,
    this.wash = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final Color? secondary;
  final bool selected;
  final bool elevated;
  final double radius;

  /// Decorative corner glow — prefer false; reserved for rare hero tiles.
  final bool showOrb;

  /// Light accent tint instead of a flat card fill.
  final bool wash;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final accentColor = _resolveAccent(context, accent) ?? scheme.primary;
    final look = context.controlLook(
      'card',
      selected: selected,
    );
    final card = look.recipe;
    final shape = ThemeChrome.cardShape(
      context,
      accent: accentColor,
      selected: selected,
    );
    // Quiet by default: accent only tints when [wash] / [selected] / orb.
    final fill = ThemeChrome.cardFillColor(
      context,
      accent: accentColor,
      selected: selected,
      wash: wash,
    );
    final wantShadow =
        elevated || selected || card.elevation > 0;
    final shadows = !wantShadow
        ? null
        : (tokens?.language.shadow.resolve(scheme, accent: accentColor) ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: elevated ? .08 : .05),
                blurRadius: elevated ? 16 : 10,
                offset: const Offset(0, 4),
              ),
            ]);

    final pad = identical(padding, const EdgeInsets.all(AppSpacing.md))
        ? look.padding
        : padding;

    final content = Stack(
      fit: StackFit.passthrough,
      children: [
        if (showOrb && ThemeChrome.paintsAtmosphere(context))
          Positioned(
            right: -18,
            top: -22,
            child: IgnorePointer(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accentColor.withValues(alpha: selected ? .2 : .08),
                      accentColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Padding(padding: pad, child: child),
      ],
    );

    final ink = look.ink;
    final glass = LiquidGlassStyle.enabled(context);
    Widget painted = Material(
      // Liquid glass paints its own (translucent) fill behind this.
      color: glass ? Colors.transparent : fill,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      clipBehavior: card.clip ? Clip.antiAlias : Clip.none,
      shape: shape,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              customBorder: shape,
              splashFactory: ThemeChrome.splashFactory(context, ink: ink),
              highlightColor: ThemeChrome.pressHighlight(
                context,
                accent: accentColor,
                ink: ink,
              ),
              splashColor: ThemeChrome.pressSplash(
                context,
                accent: accentColor,
                ink: ink,
              ),
              child: content,
            ),
    );

    if (glass) {
      painted = LiquidGlass(
        shape: shape,
        tint: selected
            ? accentColor.withValues(alpha: .10)
            : wash
                ? accentColor.withValues(alpha: .05)
                : null,
        child: painted,
      );
    }
    if (shadows != null && shadows.isNotEmpty) {
      painted = DecoratedBox(
        decoration: ShapeDecoration(shape: shape, shadows: shadows),
        child: painted,
      );
    }
    return look.decorate(painted);
  }

  /// Remaps legacy [AppColors] status tones onto the active pack.
  static Color? _resolveAccent(BuildContext context, Color? color) {
    if (color == null) return null;
    if (color == AppColors.cyan || color == AppColors.cyanOf(context)) {
      return AppColors.cyanOf(context);
    }
    if (color == AppColors.success || color == AppColors.successOf(context)) {
      return AppColors.successOf(context);
    }
    if (color == AppColors.warning || color == AppColors.warningOf(context)) {
      return AppColors.warningOf(context);
    }
    if (color == AppColors.danger || color == AppColors.dangerOf(context)) {
      return AppColors.dangerOf(context);
    }
    if (color == AppColors.primary || color == AppColors.primaryOf(context)) {
      return AppColors.primaryOf(context);
    }
    return color;
  }
}
