import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../tokens/design_palette.dart';
import 'theme_palette.dart';

/// The accents every theme offers: the colour families of Material, a warm
/// grey and ink. Each has a deeper tone for the light and a lighter one for
/// the dark, and [ThemeResolver] settles both until they can be read.
///
/// Blue is the tone Tooti starts in; teal is the one the pages were first drawn in.
/// https://m2.material.io/design/color/the-color-system.html#tools-for-picking-colors
abstract final class Accents {
  static List<ThemePaletteOption> get all => [
    for (final (id, en, fa, light, dark) in _tones)
      ThemePaletteOption(
        id: id,
        label: inLanguage(en, fa),
        accent: Color(light),
        accentDark: dark == null ? null : Color(dark),
        muted: id == warmGrey,
      ),
  ];

  static const standard = 'blue', warmGrey = 'warm_grey';

  static ThemePaletteOption? byId(String id) => all.where((o) => o.id == id).firstOrNull;

  /// The one closest to [color] to the eye: where an accent that is no longer
  /// offered goes.
  static ThemePaletteOption nearest(Color color) =>
      all.reduce((a, b) => _apart(a.accent, color) <= _apart(b.accent, color) ? a : b);

  /// How far two colours are apart, weighed as the eye does ("redmean").
  static double _apart(Color a, Color b) {
    final red = (a.r + b.r) / 2;
    final dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
    return (2 + red) * dr * dr + 4 * dg * dg + (3 - red) * db * db;
  }

  static final _tones = <(String, String, String, int, int?)>[
    ('teal', 'Teal', 'سبزآبی', DesignPalette.drawnAccent.toARGB32(), null),
    ('cyan', 'Cyan', 'فیروزه‌ای', 0xFF0097A7, 0xFF4DD0E1),
    ('light_blue', 'Light blue', 'آبی روشن', 0xFF0288D1, 0xFF4FC3F7),
    (standard, 'Blue', 'آبی', DesignPalette.standardAccent.toARGB32(), 0xFF64B5F6),
    ('indigo', 'Indigo', 'نیلی', 0xFF3949AB, 0xFF9FA8DA),
    ('deep_purple', 'Deep purple', 'بنفش تیره', 0xFF5E35B1, 0xFFB39DDB),
    ('purple', 'Purple', 'بنفش', 0xFF8E24AA, 0xFFCE93D8),
    ('pink', 'Pink', 'صورتی', 0xFFD81B60, 0xFFF48FB1),
    ('red', 'Red', 'قرمز', 0xFFD32F2F, 0xFFE57373),
    ('deep_orange', 'Deep orange', 'نارنجی تیره', 0xFFE64A19, 0xFFFF8A65),
    ('orange', 'Orange', 'نارنجی', 0xFFEF6C00, 0xFFFFB74D),
    ('amber', 'Amber', 'کهربایی', 0xFFFF8F00, 0xFFFFD54F),
    ('yellow', 'Yellow', 'زرد', 0xFFF9A825, 0xFFFFF176),
    ('lime', 'Lime', 'لیمویی', 0xFF9E9D24, 0xFFDCE775),
    ('light_green', 'Light green', 'سبز روشن', 0xFF689F38, 0xFFAED581),
    ('green', 'Green', 'سبز', 0xFF388E3C, 0xFF81C784),
    ('brown', 'Brown', 'قهوه‌ای', 0xFF6D4C41, 0xFFBCAAA4),
    (warmGrey, 'Warm grey', 'خاکستری گرم', 0xFF776E65, null),
    ('grey', 'Grey', 'خاکستری', 0xFF616161, 0xFFBDBDBD),
    ('blue_grey', 'Blue grey', 'خاکستری آبی', 0xFF546E7A, 0xFF90A4AE),
    ('ink', 'Ink', 'مرکبی', 0xFF212121, 0xFFEEEEEE),
  ];
}
