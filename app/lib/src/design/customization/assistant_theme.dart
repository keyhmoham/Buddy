import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'default_theme_packs.dart';
import '../tokens/design_language.dart';
import 'theme_pack.dart';

/// Builds an installable theme from the short brief the assistant sends.
///
/// The assistant never writes a whole pack. It names colours and a style; this
/// builds the pack on top of Sky and keeps it safe:
///
/// * only colours, one palette and a design-language preset are taken. The
///   shell layout, Elpian surfaces and bridges of a pack (which can hide
///   screens or run code) are never part of a generated theme, so nothing a
///   brief says can remove a way back;
/// * page and card colours are forced to stay readable against the app's own
///   text colour, in light and in dark, and the accent is nudged until it
///   reaches 3:1 on the card it sits on.
class AssistantTheme {
  const AssistantTheme._({
    required this.pack,
    required this.mode,
    required this.adjusted,
  });

  /// The generated pack, ready for [ThemePackController.apply].
  final ThemePack pack;

  /// Light / dark the brief asked for, or null to leave the person's choice.
  final ThemeMode? mode;

  /// True when a colour had to be changed to keep text readable.
  final bool adjusted;

  /// Text colours the app draws on page and card surfaces.
  static const _inkLight = Color(0xFF0B0B12);
  static const _inkDark = Color(0xFFF2F2F7);

  /// Smallest ratio between that text and a page / card colour.
  static const minInkContrast = 7.0;

  static const styles = <String>[
    DesignLanguage.materialExpressive,
    DesignLanguage.material,
    DesignLanguage.fluent,
    DesignLanguage.cupertino,
    DesignLanguage.flat,
    DesignLanguage.neoBrutal,
  ];

  /// A brief's `light` / `dark` maps carry `background`, `surface` and
  /// `surface_high` (also `scaffold`); the brief carries `accent` and optional
  /// `secondary`, `style`, `mode`, `name`, `description`.
  ///
  /// Throws [FormatException] with a sentence the assistant can act on.
  static AssistantTheme fromBrief(Map<String, dynamic> brief) {
    final name = '${brief['name'] ?? ''}'.trim();
    if (name.isEmpty) {
      throw const FormatException('The theme needs a name.');
    }
    final accent = _color(brief['accent'], 'accent');
    if (accent == null) {
      throw const FormatException('The theme needs an accent colour, e.g. #7C4DFF.');
    }
    final secondary = _color(brief['secondary'], 'secondary');
    final styleRaw = '${brief['style'] ?? ''}'.trim();
    final style = styles.contains(styleRaw) ? styleRaw : null;
    if (styleRaw.isNotEmpty && style == null) {
      throw FormatException(
        'Unknown style "$styleRaw". Use one of: ${styles.join(', ')}.',
      );
    }

    final json = Map<String, dynamic>.from(
      jsonDecode(DefaultThemePacks.sky.encode()) as Map,
    );
    // A pack from a brief carries colours and one language, nothing that can
    // move, hide or replace parts of the app.
    json
      ..remove('ui')
      ..remove('shell')
      ..remove('bridges')
      ..remove('parts')
      ..remove('components');

    final id = 'assistant.${_digest(brief)}';
    json['meta'] = {
      'id': id,
      'name': name.length > 40 ? name.substring(0, 40) : name,
      if ('${brief['description'] ?? ''}'.trim().isNotEmpty)
        'description': '${brief['description']}'.trim(),
      'author': 'Decillion',
      'preview_colors': [
        colorToHex(accent),
        if (secondary != null) colorToHex(secondary),
      ],
    };
    if (style != null) {
      json['language'] = DesignLanguage.presetOf(style).toJson();
    }
    json['palettes'] = [
      {
        'id': 'accent',
        'label': name,
        'accent': colorToHex(accent),
        if (secondary != null) 'secondary': colorToHex(secondary),
      },
    ];

    final tokens = Map<String, dynamic>.from(json['tokens'] as Map);
    var adjusted = false;
    for (final dark in const [false, true]) {
      final key = dark ? 'dark' : 'light';
      final base = Map<String, dynamic>.from(tokens[key] as Map);
      final given = brief[key] is Map
          ? Map<String, dynamic>.from(brief[key] as Map)
          : const <String, dynamic>{};
      Color? pick(List<String> names, String field) {
        for (final n in names) {
          final c = _color(given[n], '$key.$n');
          if (c != null) return c;
        }
        return null;
      }

      final scaffold = pick(const ['background', 'scaffold', 'page'], 'scaffold');
      final surface = pick(const ['surface', 'card'], 'surface');
      final high = pick(const ['surface_high', 'surfaceHigh'], 'surface_high');
      final ink = dark ? _inkDark : _inkLight;

      Color fix(Color c) {
        final safe = readableSurface(c, dark: dark);
        if (safe != c) adjusted = true;
        return safe;
      }

      final baseScaffold = _color(base['scaffold'], 'scaffold');
      final baseSurface = _color(base['surface'], 'surface');
      final baseHigh = _color(base['surface_high'], 'surface_high');
      final nextScaffold = fix(scaffold ?? baseScaffold ?? (dark ? const Color(0xFF0E0E14) : const Color(0xFFF1F0F7)));
      final nextSurface = fix(surface ?? baseSurface ?? nextScaffold);
      final nextHigh = fix(high ?? baseHigh ?? nextSurface);
      base['scaffold'] = colorToHex(nextScaffold);
      base['surface'] = colorToHex(nextSurface);
      base['surface_high'] = colorToHex(nextHigh);
      // Fields filled by inputs follow the card, so typed text stays readable.
      base['input_fill'] = colorToHex(fix(
        scaffold != null || surface != null
            ? Color.alphaBlend(ink.withValues(alpha: .06), nextSurface)
            : (_color(base['input_fill'], 'input_fill') ?? nextSurface),
      ));
      final onCard = AppTheme.readableOn(nextSurface, accent, 3);
      if (onCard != accent) adjusted = true;
      base['accent'] = colorToHex(onCard);
      if (secondary != null) {
        base['secondary_accent'] =
            colorToHex(AppTheme.readableOn(nextSurface, secondary, 3));
      }
      tokens[key] = base;
    }
    json['tokens'] = tokens;

    final pack = ThemePack.fromJson(json);
    final err = pack.validate();
    if (err != null) throw FormatException(err);

    final modeRaw = '${brief['mode'] ?? ''}'.trim().toLowerCase();
    final mode = switch (modeRaw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => null,
    };
    return AssistantTheme._(pack: pack, mode: mode, adjusted: adjusted);
  }

  /// [c] (made opaque) moved toward white in light mode / black in dark mode
  /// until the app's text reads on it at [minInkContrast].
  @visibleForTesting
  static Color readableSurface(Color c, {required bool dark}) {
    final ink = dark ? _inkDark : _inkLight;
    var out = c.a == 1 ? c : Color.alphaBlend(c, dark ? Colors.black : Colors.white);
    if (AppTheme.contrastRatio(out, ink) >= minInkContrast) return out;
    final toward = dark ? Colors.black : Colors.white;
    for (var i = 1; i <= 40; i++) {
      final next = Color.lerp(out, toward, i / 40)!;
      if (AppTheme.contrastRatio(next, ink) >= minInkContrast) return next;
    }
    return toward;
  }

  static Color? _color(Object? raw, String field) {
    if (raw == null || '$raw'.trim().isEmpty) return null;
    final c = parseColor('$raw'.trim());
    if (c == null) {
      throw FormatException(
        '"$raw" is not a colour for $field. Use #RRGGBB, e.g. #7C4DFF.',
      );
    }
    return c;
  }

  /// A stable id from the brief, so the same brief is the same theme.
  static String _digest(Map<String, dynamic> brief) {
    final text = jsonEncode(brief);
    var h = 0x811c9dc5;
    for (final u in text.codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }
}
