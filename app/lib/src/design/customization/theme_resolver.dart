import 'package:flutter/material.dart';

import '../standards/guard.dart';
import '../tokens/design_palette.dart';
import 'app_style.dart';
import 'palette_recipes.dart';
import 'props/props.dart';
import 'theme_pack.dart';

/// Puts a theme on: from the app's own design and the changes of a theme to
/// one value for every prop.
///
/// 1. the changes that count in this light and on this window;
/// 2. each of them settled by the rule of its prop;
/// 3. the colours: the recipe draws all of them from the accent, and what the
///    theme names itself lies over it;
/// 4. the relations between values, over the finished whole.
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
  }) {
    final own = Props.guard.settle(pack.changes.at(brightness, window));
    final values = own.values;
    final option = palette?.forBrightness(brightness);

    T value<T>(Prop<T> prop) => switch (values[prop.path]) {
      null => prop.standardIn(brightness),
      final v => prop.read(v),
    };

    // The accent a person picked, else the theme's, else the first it offers.
    final accent =
        option?.accent ??
        value(ColorProps.accent) ??
        pack.palettes.firstOrNull?.forBrightness(brightness).accent ??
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
}
