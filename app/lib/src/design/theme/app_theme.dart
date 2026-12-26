import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/default_theme_packs.dart';
import '../customization/theme_pack.dart';
import '../customization/theme_resolver.dart';
import 'material_theme.dart';

/// From a theme package to the [ThemeData] the app runs with.
abstract final class AppTheme {
  static ThemeData get dark =>
      fromPack(DefaultThemePacks.defaultPack, Brightness.dark);
  static ThemeData get light =>
      fromPack(DefaultThemePacks.defaultPack, Brightness.light);

  /// [accent] and [paletteId] are what the person chose from the accents the
  /// theme offers; a colour that is none of them is their own. [highContrast]
  /// is what they asked their device for.
  static ThemeData fromPack(
    ThemePack pack,
    Brightness brightness, {
    Color? accent,
    String? paletteId,
    WindowKind window = WindowKind.phone,
    bool highContrast = false,
  }) => fromStyle(
    ThemeResolver.resolve(
      pack,
      brightness,
      window: window,
      highContrast: highContrast,
      palette: paletteId == null && accent == null
          ? null
          : pack.resolvePalette(
              paletteId: paletteId,
              accent: accent,
              custom: true,
            ),
    ),
  );

  static ThemeData fromStyle(AppStyle style) => materialTheme(style);
}
