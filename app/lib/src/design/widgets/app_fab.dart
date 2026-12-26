import 'package:flutter/material.dart';
import 'liquid_glass.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/buddy_tokens.dart';
import '../customization/default_theme_packs.dart';
import '../theme/liquid_glass_style.dart';
import '../theme/theme_chrome.dart';
import '../tokens/control_recipe.dart';

/// M3 Expressive floating actions — opaque primary-container / on-primary-
/// container (soft tonal in light, quieter mid-tone in dark). No mist wash,
/// hairline rim, or accent bloom. Prefer [SkyFab] when a hand-rolled capsule
/// is needed; stock [FloatingActionButton] reads the same theme roles.
abstract final class AppFab {
  /// Regular / extended FAB corner (16dp).
  static const ShapeBorder shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppShape.fab)),
  );

  /// Compact FAB-like controls (messenger compose chip, mini actions).
  static const ShapeBorder smallShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppShape.fabSmall)),
  );

  /// Large FAB corner (28dp).
  static const ShapeBorder largeShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppShape.fabLarge)),
  );

  /// M3 Expressive FAB container: primary-container (or error-container).
  static Color containerOf(
    ColorScheme scheme, {
    bool danger = false,
    BuddyTokens? tokens,
  }) {
    if (danger) return scheme.errorContainer;
    // Kashi: solid ink action buttons (black on paper, pale on night blue).
    if (tokens?.packId == DefaultThemePacks.kashiId) return scheme.onSurface;
    final fab = tokens?.control('fab');
    return switch (fab?.fill) {
      FillKind.tonal => scheme.secondaryContainer,
      FillKind.outline || FillKind.text => Colors.transparent,
      _ => scheme.primaryContainer,
    };
  }

  /// Icon / label ink on [containerOf] — on-primary-container (or
  /// on-secondary-container when the pack FAB recipe is tonal).
  static Color inkOf(
    ColorScheme scheme, {
    bool danger = false,
    BuddyTokens? tokens,
  }) {
    if (danger) return scheme.onErrorContainer;
    if (tokens?.packId == DefaultThemePacks.kashiId) return scheme.surface;
    final fab = tokens?.control('fab');
    return switch (fab?.fill) {
      FillKind.tonal => scheme.onSecondaryContainer,
      _ => scheme.onPrimaryContainer,
    };
  }

  /// @Deprecated Kept for call sites mid-migration; prefer [containerOf].
  static Color mistOf(
    ColorScheme scheme, {
    bool danger = false,
    BuddyTokens? tokens,
  }) => containerOf(scheme, danger: danger, tokens: tokens);

  /// Hairline only when the pack recipe asks for a border (e.g. neo-brutal).
  static Color? rimOf(
    ColorScheme scheme, {
    bool danger = false,
    BuddyTokens? tokens,
  }) {
    final fab = tokens?.control('fab');
    if (fab == null || fab.borderWidth <= 0) return null;
    final accent = danger ? scheme.error : scheme.primary;
    return accent.withValues(alpha: fab.borderAlpha);
  }

  static ShapeBorder shapeOf(
    ColorScheme scheme, {
    double? radius,
    bool danger = false,
    BuddyTokens? tokens,
  }) {
    final fab = tokens?.control('fab');
    final rim = rimOf(scheme, danger: danger, tokens: tokens);
    if (fab != null && radius == null) {
      return fab.border(sideColor: rim);
    }
    return RoundedRectangleBorder(
      borderRadius: BorderRadius.all(
        Radius.circular(radius ?? tokens?.radiusFab ?? AppShape.fab),
      ),
      side: rim == null ? BorderSide.none : BorderSide(color: rim),
    );
  }

  /// Neutral depth under floating chrome (no accent bloom).
  static List<BoxShadow> glowOf(ColorScheme scheme, {bool danger = false}) {
    final dark = scheme.brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? .28 : .10),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ];
  }

  /// Opaque M3 container fill for hand-rolled FABs ([SkyFab]).
  static Decoration decorationOf(
    ColorScheme scheme, {
    double? radius,
    bool danger = false,
    bool glow = false,
    BuddyTokens? tokens,
  }) {
    final fill = containerOf(scheme, danger: danger, tokens: tokens);
    final fab = tokens?.control('fab');
    final recipe = fab == null
        ? ControlRecipe(
            shape: ShapeKind.rounded,
            radius: radius ?? tokens?.radiusFab ?? AppShape.fab,
          )
        : (radius != null ? fab.copyWith(radius: radius) : fab);
    final rim = rimOf(scheme, danger: danger, tokens: tokens);
    final shape = ThemeChrome.outlinedBorder(
      recipe,
      sideColor: rim,
      borderWidth: rim == null ? 0 : recipe.borderWidth,
    );
    final shadows = glow
        ? (tokens?.language.shadow.resolve(
                scheme,
                accent: danger ? scheme.error : scheme.primary,
              ) ??
              glowOf(scheme, danger: danger))
        : null;
    return ShapeDecoration(color: fill, shape: shape, shadows: shadows);
  }

  /// M3 Expressive selected-tab indicator ([SegmentedTabBar] / [HomeTabBar]):
  /// opaque [ColorScheme.secondaryContainer] — soft accent tonal in light,
  /// quieter accent mid-tone in dark (not full primary, no bubble chrome).
  static BoxDecoration tabIndicatorOf(
    ColorScheme scheme, {
    double? radius,
    BuddyTokens? tokens,
  }) {
    final nav = tokens?.control('nav_pill');
    final r = radius ?? nav?.radius ?? 22;
    final corners = nav?.borderRadius ?? BorderRadius.circular(r);
    return BoxDecoration(
      color: scheme.secondaryContainer,
      borderRadius: corners,
    );
  }

  /// Ink drawn on [tabIndicatorOf] — [ColorScheme.onSecondaryContainer].
  static Color tabIndicatorInkOf(ColorScheme scheme) =>
      scheme.onSecondaryContainer;

  static Color backgroundOf(BuildContext context, {bool danger = false}) =>
      containerOf(
        Theme.of(context).colorScheme,
        danger: danger,
        tokens: BuddyTokens.maybeOf(context),
      );

  static Color foregroundOf(BuildContext context, {bool danger = false}) =>
      inkOf(
        Theme.of(context).colorScheme,
        danger: danger,
        tokens: BuddyTokens.maybeOf(context),
      );
}

/// M3 Expressive floating action — solid primary-container capsule.
class SkyFab extends StatelessWidget {
  const SkyFab({
    super.key,
    required this.onPressed,
    this.icon,
    this.label,
    this.tooltip,
    this.heroTag,
    this.mini = false,
    this.danger = false,
    this.circle = false,
  });

  final VoidCallback? onPressed;
  final IconData? icon;
  final String? label;
  final String? tooltip;
  final Object? heroTag;
  final bool mini;
  final bool danger;

  /// A round button (icon only), to sit with round controls in a row; the
  /// pack's colours, rim and ink still apply.
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final fab = tokens?.control('fab');
    final radius = mini
        ? (tokens?.radiusFabSmall ?? AppShape.fabSmall)
        : (fab?.radius ?? tokens?.radiusFab ?? AppShape.fab);
    // Liquid glass: a translucent container with the glass sheen and rim on
    // top. The ink is re-checked against the see-through fill.
    final glass = LiquidGlassStyle.enabled(context)
        ? LiquidGlassStyle.accent(
            base: AppFab.containerOf(scheme, danger: danger, tokens: tokens),
            ink: AppFab.inkOf(scheme, danger: danger, tokens: tokens),
            page: Theme.of(context).scaffoldBackgroundColor,
            brightness: scheme.brightness,
            flat: tokens?.flatCards ?? false,
          )
        : null;
    final ink = glass?.ink ??
        AppFab.inkOf(scheme, danger: danger, tokens: tokens);
    final iconSz = tokens?.language.iconSize ?? (mini ? 20 : 22);
    final pad = label == null
        ? EdgeInsets.all(mini ? 10 : (fab?.paddingV ?? 14))
        : EdgeInsetsDirectional.fromSTEB(
            mini ? 12 : (fab?.paddingH ?? 14),
            mini ? 10 : (fab?.paddingV ?? 12),
            mini ? 14 : ((fab?.paddingH ?? 14) + 4),
            mini ? 10 : (fab?.paddingV ?? 12),
          );
    final body = IconTheme.merge(
      data: IconThemeData(color: ink, size: mini ? 20 : iconSz),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: ink,
          fontWeight: FontWeight.w700,
          fontSize: mini ? 12.5 : 14,
          letterSpacing: -.1,
        ),
        child: Padding(
          padding: pad,
          child: label == null
              ? Icon(icon ?? AppIcons.plus)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: mini ? 18 : 18),
                      SizedBox(width: mini ? 6 : 8),
                    ],
                    Text(label!),
                  ],
                ),
        ),
      ),
    );
    final inkKind =
        fab?.ink ?? tokens?.language.interaction.ink ?? InkKind.ripple;
    final rim = AppFab.rimOf(scheme, danger: danger, tokens: tokens);
    final shape = circle
        ? CircleBorder(
            side: rim == null
                ? BorderSide.none
                : BorderSide(color: rim, width: fab?.borderWidth ?? 1),
          )
        : AppFab.shapeOf(
            scheme,
            radius: mini ? radius : null,
            danger: danger,
            tokens: tokens,
          );
    final elevation = fab?.elevation ?? 0;
    final shadows = elevation > 0
        ? tokens?.language.shadow.resolve(
            scheme,
            accent: danger ? scheme.error : scheme.primary,
          )
        : null;
    Widget button = Material(
      color: glass?.mid ??
          AppFab.containerOf(scheme, danger: danger, tokens: tokens),
      elevation: elevation > 0 ? elevation : (glass != null ? 0 : 3),
      shadowColor: scheme.shadow,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: InkWell(
        onTap: onPressed,
        customBorder: shape,
        splashFactory: ThemeChrome.splashFactory(context, ink: inkKind),
        splashColor: ThemeChrome.pressSplash(
          context,
          accent: ink,
          ink: inkKind,
        ),
        highlightColor: ThemeChrome.pressHighlight(
          context,
          accent: ink,
          ink: inkKind,
        ),
        child: body,
      ),
    );
    // The glass sheen and rim wrap the whole Material, not just the label
    // box: inside the InkWell they were sized to the content only.
    if (glass != null) {
      button = LiquidGlass(
        shape: shape,
        accent: glass,
        fill: false,
        child: button,
      );
    }
    if (shadows != null && shadows.isNotEmpty) {
      button = DecoratedBox(
        decoration: ShapeDecoration(shape: shape, shadows: shadows),
        child: button,
      );
    }
    if (heroTag != null) {
      button = Hero(tag: heroTag!, child: button);
    }
    if (tooltip == null || tooltip!.isEmpty) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
