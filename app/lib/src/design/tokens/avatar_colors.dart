import 'package:flutter/painting.dart';

/// The colours of the avatars without a picture. Who it is chooses one of
/// them, by name, so the same person, chat or space looks the same on every
/// page and on every device.
///
/// A white letter in the middle of each has at least 3 to 1 against it, what
/// WCAG asks for large text. `test/design/tokens/avatar_colors_test.dart`
/// holds them to it.
abstract final class AvatarColors {
  static const all = <(Color, Color)>[
    (Color(0xFF1B6FC6), Color(0xFF4DA7ED)), // blue
    (Color(0xFF8A4FD0), Color(0xFFF06A9E)), // violet
    (Color(0xFFE07A1F), Color(0xFFD0432F)), // orange
    (Color(0xFF0B8379), Color(0xFF43AE7D)), // teal
    (Color(0xFF3C4257), Color(0xFF8286A3)), // slate
    (Color(0xFF4453C4), Color(0xFF8E8CF0)), // indigo
    (Color(0xFFC62F4B), Color(0xFFF07A6A)), // red
    (Color(0xFF0B738E), Color(0xFF33ADC3)), // cyan
    (Color(0xFF56701B), Color(0xFF9BA843)), // olive
    (Color(0xFF7A5240), Color(0xFFC99A6E)), // brown
    (Color(0xFFA8328F), Color(0xFFE67CC0)), // magenta
    (Color(0xFF277A3C), Color(0xFF5DB049)), // green
  ];

  static (Color, Color) of(String name) {
    var hash = 0;
    for (final unit in _plain(name).codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return all[(hash ^ (hash >> 7)) % all.length];
  }

  /// From the corner the light comes from to the one across.
  static LinearGradient gradient(String name) {
    final (from, to) = of(name);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [from, to],
    );
  }

  /// `@Sara` and `sara ` are one person.
  static String _plain(String name) =>
      name.trim().replaceFirst(RegExp('^[@#]'), '').toLowerCase();
}
