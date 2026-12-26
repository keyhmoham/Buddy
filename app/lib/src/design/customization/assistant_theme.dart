import 'dart:convert';

import 'package:flutter/material.dart';

import '../standards/contrast.dart';
import '../standards/guard.dart';
import '../standards/rule.dart';
import 'design_styles.dart';
import 'props/props.dart';
import 'theme_pack.dart';
import 'theme_pack_codec.dart';
import 'app_style.dart';

/// Builds an installable theme from the short brief the assistant sends.
///
/// The brief names colours, a style, and any props of the design by their
/// paths. The theme made from it is a list of changes like any other, so the
/// standards hold it: text stays readable and every size within its range.
/// Pages, programs and bridges a pack can also carry (which can hide screens
/// or run code) are never taken from a brief, so nothing it says can remove a
/// way back.
class AssistantTheme {
  const AssistantTheme._({
    required this.pack,
    required this.mode,
    required this.findings,
  });

  /// The generated pack, ready for `ThemePackController.apply`.
  final ThemePack pack;

  /// Light / dark the brief asked for, or null to leave the person's choice.
  final ThemeMode? mode;

  /// What the standards changed about the brief.
  final List<Finding> findings;

  bool get adjusted => findings.isNotEmpty;

  static const styles = DesignStyles.names;

  /// A brief's `light` / `dark` maps carry `background` and `surface`; the
  /// brief carries `accent` and optional `secondary`, `style`, `mode`, `name`,
  /// `description`, and `props`: `{"shape.card": 12, ...}`.
  ///
  /// Throws [FormatException] with a sentence the assistant can act on.
  static AssistantTheme fromBrief(Map<String, dynamic> brief) {
    final name = '${brief['name'] ?? ''}'.trim();
    if (name.isEmpty) {
      throw const FormatException('The theme needs a name.');
    }
    final accent = _color(brief['accent'], 'accent');
    if (accent == null) {
      throw const FormatException(
        'The theme needs an accent colour, e.g. #7C4DFF.',
      );
    }
    final secondary = _color(brief['secondary'], 'secondary');
    final style = '${brief['style'] ?? ''}'.trim();
    if (style.isNotEmpty && !styles.contains(style)) {
      throw FormatException(
        'Unknown style "$style". Use one of: ${styles.join(', ')}.',
      );
    }

    final moved = <Finding>[];
    final description = '${brief['description'] ?? ''}'.trim();
    final label = name.length > 40 ? name.substring(0, 40) : name;
    final pack = ThemePack(
      meta: ThemePackMeta(
        id: 'assistant.${_digest(brief)}',
        name: label,
        description: description,
        author: 'Decillion',
        previewColors: [accent, ?secondary],
      ),
      changes: DesignStyles.of(style).merge(
        ThemeChanges(
          all: _props(brief['props']),
          light: _ground(brief, 'light', moved),
          dark: _ground(brief, 'dark', moved),
        ),
      ),
      palettes: [
        ThemePaletteOption(
          id: 'accent',
          label: label,
          accent: accent,
          secondary: secondary,
        ),
      ],
    );
    final err = pack.validate();
    if (err != null) throw FormatException(err);

    return AssistantTheme._(
      pack: pack,
      mode: switch ('${brief['mode'] ?? ''}'.trim().toLowerCase()) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => null,
      },
      // What holds in light and in dark is said once.
      findings: {
        for (final f in [
          ...moved,
          for (final b in Brightness.values)
            ...ThemeResolver.resolve(pack, b).findings,
        ])
          '$f': f,
      }.values.toList(),
    );
  }

  /// The page and the cards of one light; what had to change about them goes
  /// into [moved].
  static Map<String, Object?> _ground(
    Map<String, dynamic> brief,
    String key,
    List<Finding> moved,
  ) {
    final given = brief[key];
    if (given is! Map) return const {};
    Color? pick(ColorProp prop, List<String> names) {
      for (final n in names) {
        final c = _color(given[n], '$key.$n');
        if (c == null) continue;
        final used = readableSurface(c, dark: key == 'dark');
        if (used != c) {
          moved.add(
            Finding(
              name: prop.path,
              asked: colorToHex(c),
              used: colorToHex(used),
              why: 'In light the ground is light, and in dark it is dark.',
              source: StandardSource.wcagContrast,
            ),
          );
        }
        return used;
      }
      return null;
    }

    final page = pick(ColorProps.page, const ['background', 'scaffold', 'page']);
    final card = pick(ColorProps.card, const ['surface', 'card', 'surface_high']);
    return {
      if (page != null) ColorProps.page.path: colorToHex(page),
      if (card != null) ColorProps.card.path: colorToHex(card),
    };
  }

  /// The props a brief names itself. Which places the app has is not one of
  /// them.
  static Map<String, Object?> _props(Object? raw) {
    if (raw == null) return const {};
    if (raw is! Map) {
      throw const FormatException(
        '"props" is a map from the path of a prop to its value.',
      );
    }
    final out = <String, Object?>{};
    for (final e in raw.entries) {
      final prop = Props.byPath['${e.key}'];
      if (prop == null) {
        throw FormatException('There is no prop "${e.key}".');
      }
      if (prop is OrderProp) {
        throw FormatException('"${e.key}" is for the person to choose.');
      }
      out[prop.path] = e.value;
    }
    return out;
  }

  /// [c] without transparency, moved towards white in light and black in dark
  /// until text of one ink can be read on it.
  @visibleForTesting
  static Color readableSurface(Color c, {required bool dark}) {
    final far = dark ? Colors.black : Colors.white;
    final ink = dark ? Colors.white : Colors.black;
    final solid = c.a == 1 ? c : Color.alphaBlend(c, far);
    for (var i = 0; i < 40; i++) {
      final next = Color.lerp(solid, far, i / 40)!;
      if (contrastRatio(next, ink) >= 9) return next;
    }
    return far;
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
    var h = 0x811c9dc5;
    for (final u in jsonEncode(brief).codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }
}
