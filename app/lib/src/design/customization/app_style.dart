import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../standards/guard.dart';
import '../tokens/design_palette.dart';
import 'props/props.dart';
import 'theme_pack.dart';
import 'theme_ui_spec.dart';
import 'palette_recipes.dart';

/// The design as it is right now: the app's own, with the changes of the
/// theme that is on, held to the standards.
///
/// Widgets read it one prop at a time: `context.style(ShapeProps.card)`.
@immutable
class AppStyle extends ThemeExtension<AppStyle> {
  const AppStyle({
    required this.pack,
    required this.brightness,
    required this.window,
    required this.palette,
    required this.values,
    this.findings = const [],
  });

  /// The theme this comes from.
  final ThemePack pack;
  String get themeId => pack.id;

  final Brightness brightness;
  final WindowKind window;
  final DesignPalette palette;

  /// What differs from the app's own design, by the path of the prop.
  final Map<String, Object?> values;

  /// Where the theme asked for something the standards do not allow, and what
  /// it got instead.
  final List<Finding> findings;

  /// What the theme draws itself, and how it names things for mini apps.
  ThemeUiSpec get ui => pack.ui;
  ThemeBridges get bridges => pack.bridges;

  bool get dark => brightness == Brightness.dark;

  /// The value of [prop].
  T call<T>(Prop<T> prop) {
    final v = values[prop.path];
    return v == null ? prop.standardIn(brightness) : prop.read(v);
  }

  /// The accent of one place of the app: its own, or the accent.
  Color accentOf(ColorProp part) => call(part) ?? palette.accent;

  static AppStyle? maybeOf(BuildContext context) =>
      Theme.of(context).extension<AppStyle>();

  static AppStyle of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppStyle>() ?? standard(theme.brightness);
  }

  /// The app's own design, for a widget that stands outside the app.
  static AppStyle standard(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static final _light = ThemeResolver.standard(Brightness.light);
  static final _dark = ThemeResolver.standard(Brightness.dark);

  @override
  AppStyle copyWith() => this;

  @override
  AppStyle lerp(AppStyle? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension DesignPaletteContext on BuildContext {
  DesignPalette get palette => AppStyle.of(this).palette;
}

/// Puts a theme on: from the app's own design and the changes of a theme to
/// one value for every prop.
///
/// 1. the changes that count in this light and on this window;
/// 2. each of them settled by the rule of its prop;
/// 3. the colours: the recipe draws all of them from the accent, and what the
///    theme names itself lies over it;
/// 4. the relations between values, over the finished whole.
///
/// What a person asked their device for (more contrast) is no part of the
/// theme and wins over it.
abstract final class ThemeResolver {
  static AppStyle standard(Brightness brightness) => resolve(
    const ThemePack(meta: ThemePackMeta(id: '', name: '')),
    brightness,
  );

  static AppStyle resolve(
    ThemePack pack,
    Brightness brightness, {
    WindowKind window = WindowKind.phone,
    ThemePaletteOption? palette,
    bool highContrast = false,
  }) {
    final own = Props.guard.settle(pack.changes.at(brightness, window));
    final values = {
      ...own.values,
      if (highContrast) ..._highContrast(own.values),
    };
    // The accent a person picked, else the theme's, else the first it offers.
    final option =
        (palette ??
                (values.containsKey(ColorProps.accent.path)
                    ? null
                    : pack.defaultPalette))
            ?.forBrightness(brightness);

    T value<T>(Prop<T> prop) => switch (values[prop.path]) {
      null => prop.standardIn(brightness),
      final v => prop.read(v),
    };

    final accent =
        option?.accent ??
        value(ColorProps.accent) ??
        DesignPalette.standardAccent;
    final text = value(ColorProps.textContrast);
    final given = {
      ...values,
      for (final (role, color) in [
        (ColorProps.secondaryAccent, option?.secondary),
        (ColorProps.success, option?.success),
        (ColorProps.warning, option?.warning),
        (ColorProps.danger, option?.danger),
      ])
        if (color != null && values[role.path] == null) role.path: color,
    };
    final drawn = PaletteRecipes.draw(
      value(ColorProps.recipe),
      accent: accent,
      brightness: brightness,
      given: given,
      tint: value(ColorProps.tint),
      text: text,
      muted: option?.muted ?? false,
    );

    final whole = <String, Object?>{
      for (final p in Props.all)
        if (p is NumberProp) p.path: p.standardIn(brightness),
      for (final e in drawn.entries) e.key.path: e.value,
      ...values,
      for (final role in ColorProps.roles) role.path: ?given[role.path],
      ColorProps.accent.path: drawn[ColorProps.accent],
      if (highContrast)
        ColorProps.island.path:
            (given[ColorProps.island.path] as Color? ??
                    drawn[ColorProps.island]!)
                .withValues(alpha: 1),
    };
    final related = Props.guard.relate(whole);
    // What the theme did not choose itself is no finding about the theme.
    final findings = <Finding>[
      ...own.findings,
      for (final f in related.findings)
        if (given.containsKey(f.name)) f,
    ];
    return AppStyle(
      pack: pack,
      brightness: brightness,
      window: window,
      palette: DesignPalette(brightness, related.values),
      values: related.values,
      findings: findings,
    );
  }

  /// What becomes of [values] for a person who needs more contrast: stricter
  /// text and controls, nothing that shines through, an edge round everything.
  static Map<String, Object?> _highContrast(Map<String, Object?> values) {
    double most(NumberProp p, double least) => math.max(
      (values[p.path] as double?) ?? p.standard,
      least,
    );
    return {
      for (final (prop, least) in const [
        (ColorProps.textContrast, 7.0),
        (ColorProps.shapeContrast, 4.5),
        (ShapeProps.cardLine, 1.0),
        (ShapeProps.fieldLine, 1.0),
        (ShapeProps.floatLine, 1.0),
        (SurfaceProps.cardOpacity, 1.0),
        (SurfaceProps.overlayOpacity, 1.0),
        (SurfaceProps.barOpacity, 1.0),
      ])
        prop.path: most(prop, least),
    };
  }
}
