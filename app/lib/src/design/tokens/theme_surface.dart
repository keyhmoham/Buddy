import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_shape.dart';
import 'app_surfaces.dart';
import 'buddy_tokens.dart';
import '../customization/default_theme_packs.dart';
import 'design_language.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/theme_chrome.dart';

/// What a surface *is*, not what colour it happens to be.
///
/// Widgets ask for a role; this file is the only place that decides how the
/// active pack paints it (flat tone, hairline card, liquid glass, …). A new
/// pack or a new material only has to be taught here — never at call sites.
enum SurfaceRole {
  /// The full-bleed page behind everything (tabs, screens, panes).
  page,

  /// A docked, full-height region beside or above content: side rails,
  /// navigation panes, header bars. It is the ground the cards of its
  /// contents sit on, so under liquid glass it is the page itself (cards
  /// must stay raised against it); flat packs give it their own tone. A
  /// hairline ([ThemeSurface.edge]) separates it from its neighbours.
  pane,

  /// A raised in-page container: cards, panels, list groups, tiles.
  card,

  /// Floating chrome that sits above content: menus, popups, dialogs,
  /// sheets, floating panels. Denser than a card so text stays legible.
  overlay,

  /// A recessed well *inside* a card or page: code blocks, attachment
  /// previews, field backgrounds, thumbnails' placeholders. Never glass —
  /// glass on glass is muddy and costs a layer — just a tonal step.
  inset,

  /// A quieter [inset]: striping, hover rows, secondary wells.
  insetSoft,

  /// A control lifted out of a track or card: the selected segment of a
  /// segmented control. Flat packs raise it as a surface on a hairline; under
  /// liquid glass it is a see-through accent tint with no outline.
  raised,
}

/// Resolves a [SurfaceRole] to a colour or a decoration for the active theme.
///
/// This is the single implementation behind [ThemeChrome.cardFillColor],
/// [ThemeChrome.cardDecoration], the Material theme's dialog / menu / card
/// fills and every `surfaceColor` / `surfaceDecoration` call.
abstract final class ThemeSurface {
  /// Colour of [role] for [scheme] / [tokens] without a [BuildContext], so
  /// `ThemeData` can use it too. [page] is the scaffold colour; [liquid]
  /// says whether the pack paints liquid glass (see [LiquidGlassStyle]).
  static Color resolve(
    SurfaceRole role, {
    required ColorScheme scheme,
    required Color page,
    BuddyTokens? tokens,
    bool liquid = false,
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final flat = DefaultThemePacks.isFlat(tokens?.packId);
    switch (role) {
      case SurfaceRole.page:
        return page;
      case SurfaceRole.pane:
        return liquid ? page : scheme.surfaceContainerLow;
      case SurfaceRole.card:
        return _card(
          scheme,
          tokens,
          liquid: liquid,
          accent: accent,
          selected: selected,
          wash: wash,
        );
      case SurfaceRole.overlay:
        if (liquid) {
          return LiquidGlassStyle.resolve(scheme, tokens, thick: true).mid;
        }
        if (flat) {
          return tokens?.packId == DefaultThemePacks.kashiId
              ? scheme.surface
              : scheme.surfaceContainerHigh;
        }
        return AppSurfaces.overlay(scheme, tokens: tokens);
      case SurfaceRole.inset:
        if (liquid) {
          return (dark ? Colors.white : scheme.onSurface).withValues(
            alpha: dark ? .07 : .05,
          );
        }
        return scheme.surfaceContainerHighest;
      case SurfaceRole.insetSoft:
        if (liquid) {
          return (dark ? Colors.white : scheme.onSurface).withValues(
            alpha: dark ? .04 : .03,
          );
        }
        return scheme.surfaceContainerLow;
      case SurfaceRole.raised:
        return liquid
            ? scheme.primary.withValues(alpha: dark ? .22 : .12)
            : scheme.surface;
    }
  }

  /// [resolve] for a widget: reads the theme, tokens and the accessibility
  /// setting that turns glass off.
  static Color color(
    BuildContext context,
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) {
    final theme = Theme.of(context);
    return resolve(
      role,
      scheme: theme.colorScheme,
      page: theme.scaffoldBackgroundColor,
      tokens: BuddyTokens.maybeOf(context),
      liquid: LiquidGlassStyle.enabled(context),
      accent: accent,
      selected: selected,
      wash: wash,
    );
  }

  /// The `card` role: the pack's recipe decides between a solid tone, a
  /// frosted tint and liquid glass.
  static Color _card(
    ColorScheme scheme,
    BuddyTokens? tokens, {
    required bool liquid,
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) {
    final card = tokens?.control('card');
    final accentColor = accent ?? scheme.primary;
    final cardFill = liquid
        ? LiquidGlassStyle.resolve(scheme, tokens).mid
        : AppSurfaces.card(scheme, tokens: tokens);
    final fillKind = card?.fill ?? FillKind.solid;
    final flat = DefaultThemePacks.isFlat(tokens?.packId);
    if (flat && (fillKind == FillKind.solid || fillKind == FillKind.tonal)) {
      if (selected) return scheme.secondaryContainer;
      // Whisper of accent over a neutral surface — the full container colour
      // is far too loud for in-page cards (both light and dark).
      if (wash) {
        return Color.alphaBlend(
          scheme.primaryContainer.withValues(alpha: .22),
          scheme.surfaceContainerLow,
        );
      }
      // Kashi cards sit raised on the page; Paper cards are a tone darker.
      return tokens?.packId == DefaultThemePacks.kashiId
          ? scheme.surface
          : scheme.surfaceContainerHigh;
    }
    if (selected) {
      return Color.alphaBlend(accentColor.withValues(alpha: .10), cardFill);
    }
    if (wash) {
      return Color.alphaBlend(accentColor.withValues(alpha: .05), cardFill);
    }
    if (liquid) return cardFill;
    // Prefer an opaque pack surface for in-page cards; glass stays for
    // overlays.
    return switch (fillKind) {
      FillKind.solid || FillKind.tonal => scheme.surface,
      FillKind.glass || FillKind.gradient => cardFill,
      FillKind.outline || FillKind.text => Colors.transparent,
    };
  }

  /// The hairline for [role]'s outline, for call sites that draw their own
  /// border (a panel edge, a divider on a card). Cards follow the pack's
  /// `card_borders`; overlays always keep an edge so they read against the
  /// scrim; under liquid glass the edge is the glass line. Insets and the
  /// page have none.
  static BorderSide edge(BuildContext context, SurfaceRole role) {
    switch (role) {
      case SurfaceRole.page:
      case SurfaceRole.inset:
      case SurfaceRole.insetSoft:
        return BorderSide.none;
      case SurfaceRole.raised:
        if (LiquidGlassStyle.enabled(context)) return BorderSide.none;
        return BorderSide(
          color: AppSurfaces.cardBorder(Theme.of(context).colorScheme),
        );
      case SurfaceRole.pane:
        // A divider between regions, not an outline: it stays in every pack.
        return BorderSide(
          color: AppSurfaces.cardBorder(Theme.of(context).colorScheme),
        );
      case SurfaceRole.card:
        if (!ThemeChrome.cardBorders(context)) return BorderSide.none;
      case SurfaceRole.overlay:
        break;
    }
    if (LiquidGlassStyle.enabled(context)) {
      return BorderSide(
        color: LiquidGlassStyle.of(
          context,
          thick: role == SurfaceRole.overlay,
        ).line,
      );
    }
    return BorderSide(
      color: AppSurfaces.cardBorder(Theme.of(context).colorScheme),
    );
  }

  /// A [BoxDecoration] for [role] — for `Container` / `DecoratedBox` call
  /// sites that cannot be a `GlassSurface`.
  ///
  /// Cards and overlays get the pack's shape, hairline and shadow; under
  /// liquid glass they also get the glass gradient and edge (without the
  /// backdrop blur, which is only worth its layer on surfaces that float).
  /// Insets and the page are plain tonal fills with the given corners.
  static BoxDecoration decoration(
    BuildContext context,
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool elevated = false,
    bool wash = false,
    double? radiusOverride,
    BorderRadius? borderRadius,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final liquid = LiquidGlassStyle.enabled(context);
    final accentColor = accent ?? scheme.primary;
    final corners =
        borderRadius ??
        ThemeChrome.softCardCorners(context, radiusOverride ?? AppShape.inner);
    if (role == SurfaceRole.page ||
        role == SurfaceRole.pane ||
        role == SurfaceRole.inset ||
        role == SurfaceRole.insetSoft ||
        role == SurfaceRole.raised) {
      return BoxDecoration(
        color: color(context, role),
        borderRadius:
            role == SurfaceRole.page || role == SurfaceRole.pane ? null : corners,
      );
    }
    final card = tokens?.control('card');
    final thick = role == SurfaceRole.overlay;
    final glass = liquid ? LiquidGlassStyle.of(context, thick: thick) : null;
    final fill = color(
      context,
      role,
      accent: accent,
      selected: selected,
      wash: wash,
    );
    final borderW = selected
        ? math.max(card?.borderWidth ?? 0, 1.4)
        : (card?.borderWidth ?? 0);
    final Border? border;
    if (selected) {
      border = Border.all(
        color: accentColor.withValues(alpha: .55),
        width: math.max(borderW, 1.4),
      );
    } else if (glass != null) {
      border = Border.all(color: glass.line);
    } else if (borderW > 0) {
      border = Border.all(
        color: AppSurfaces.cardBorder(scheme).withValues(
          alpha: card != null && card.borderWidth > 0 ? card.borderAlpha : 1,
        ),
        width: borderW,
      );
    } else {
      border = null;
    }
    final wantShadow =
        elevated || selected || (card != null && card.elevation > 0);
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
    // A tinted glass card (selected / wash) keeps one flat colour so the
    // tint is not lost; a plain one gets the vertical glass gradient.
    final gradient = glass != null && !selected && !wash
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [glass.top, glass.bottom],
          )
        : null;
    return BoxDecoration(
      color: gradient == null ? fill : null,
      gradient: gradient,
      borderRadius: corners,
      border: border,
      boxShadow: shadows,
    );
  }
}

/// `context.surfaceColor(SurfaceRole.inset)` / `.surfaceDecoration(...)`.
extension SurfaceRoleContext on BuildContext {
  Color surfaceColor(
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) => ThemeSurface.color(
    this,
    role,
    accent: accent,
    selected: selected,
    wash: wash,
  );

  BorderSide surfaceEdge(SurfaceRole role) => ThemeSurface.edge(this, role);

  BoxDecoration surfaceDecoration(
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool elevated = false,
    bool wash = false,
    double? radius,
    BorderRadius? borderRadius,
  }) => ThemeSurface.decoration(
    this,
    role,
    accent: accent,
    selected: selected,
    elevated: elevated,
    wash: wash,
    radiusOverride: radius,
    borderRadius: borderRadius,
  );
}
