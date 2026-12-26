import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../standards/rule.dart';
import '../tokens/design_palette.dart';
import 'color_codec.dart';
import 'props/props.dart';
import 'theme_changes.dart';
import 'theme_pack_v1.dart';
import 'theme_palette.dart';
import 'theme_resolver.dart';
import 'theme_ui_spec.dart';

export 'color_codec.dart';
export 'theme_changes.dart';
export 'theme_palette.dart';

const themePackSchema = 'decillion.theme/v1';
const themePackMaxBytes = 512 * 1024;

/// A theme: a named package of changes to the design of the app.
///
/// An empty package is the app's own design. Everything a theme says is in
/// [changes], one prop at a time; [palettes] are the accents it offers, and
/// [ui] what it draws itself in the places the app leaves open.
@immutable
class ThemePack {
  const ThemePack({
    required this.meta,
    this.changes = const ThemeChanges(),
    this.palettes = const [],
    this.ui = const ThemeUiSpec(),
    this.bridges = const ThemeBridges(),
  });

  final ThemePackMeta meta;
  final ThemeChanges changes;
  final List<ThemePaletteOption> palettes;
  final ThemeUiSpec ui;
  final ThemeBridges bridges;

  String get id => meta.id;

  /// The accents to offer in the settings: those of the theme, or the one it
  /// is drawn with.
  List<ThemePaletteOption> get selectablePalettes => palettes.isNotEmpty
      ? palettes
      : [
          ThemePaletteOption(
            id: 'default',
            label: appL10n.defaultLabel,
            accent:
                ColorRule.parseHex(
                  '${changes.light[ColorProps.accent.path] ?? changes.all[ColorProps.accent.path]}',
                ) ??
                DesignPalette.standardAccent,
          ),
        ];

  ThemePaletteOption get defaultPalette => selectablePalettes.first;

  /// The accent to use: the one chosen by its id, else by its colour, else a
  /// colour of the person's own, else the first of the theme.
  ThemePaletteOption resolvePalette({
    String? paletteId,
    Color? accent,
    bool custom = false,
  }) {
    final options = selectablePalettes;
    for (final o in options) {
      if (paletteId != null && o.id == paletteId) return o;
    }
    if (accent != null) {
      for (final o in options) {
        if (o.accent.toARGB32() == accent.toARGB32()) return o;
      }
      if (custom) {
        return ThemePaletteOption(
          id: 'custom',
          label: appL10n.custom,
          accent: accent,
        );
      }
    }
    return options.first;
  }

  ThemePack copyWith({
    ThemePackMeta? meta,
    ThemeChanges? changes,
    List<ThemePaletteOption>? palettes,
    ThemeUiSpec? ui,
    ThemeBridges? bridges,
  }) => ThemePack(
    meta: meta ?? this.meta,
    changes: changes ?? this.changes,
    palettes: palettes ?? this.palettes,
    ui: ui ?? this.ui,
    bridges: bridges ?? this.bridges,
  );

  Map<String, dynamic> toJson() {
    final uiJson = ui.toJson();
    return {
      'schema': themePackSchema,
      'meta': meta.toJson(),
      // The node asks for tokens in every theme, and the older client draws
      // with these few.
      'tokens': {
        for (final b in Brightness.values.reversed) b.name: _tokens(b),
      },
      'design': changes.toJson(),
      if (palettes.isNotEmpty)
        'palettes': [for (final p in palettes) p.toJson()],
      if (uiJson.isNotEmpty) 'ui': uiJson,
      if (!bridges.isEmpty) 'bridges': bridges.toJson(),
    };
  }

  Map<String, dynamic> _tokens(Brightness brightness) {
    final p = ThemeResolver.resolve(this, brightness).palette;
    return {
      'accent': colorToHex(p.accent),
      'scaffold': colorToHex(p.page),
      'surface': colorToHex(p.card),
    };
  }

  String encode() => jsonEncode(toJson());

  static ThemePack decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('theme pack must be a JSON object');
    }
    return fromJson(Map<String, dynamic>.from(decoded));
  }

  static ThemePack? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return decode(raw);
    } catch (_) {
      return null;
    }
  }

  static ThemePack fromJson(Map<String, dynamic> json) {
    final schema = '${json['schema'] ?? themePackSchema}';
    if (schema != themePackSchema) {
      throw FormatException('unsupported theme schema: $schema');
    }
    final meta = json['meta'];
    if (meta is! Map) {
      throw const FormatException('theme pack meta required');
    }
    final design = json['design'];
    if (design is! Map && json['tokens'] is! Map) {
      throw const FormatException('theme pack tokens required');
    }
    Map<String, dynamic> map(Object? raw) =>
        raw is Map ? Map<String, dynamic>.from(raw) : const {};
    return ThemePack(
      meta: ThemePackMeta.fromJson(map(meta)),
      changes: design is Map
          ? ThemeChanges.fromJson(map(design))
          : changesOfV1(json),
      palettes: [
        if (json['palettes'] case final List<dynamic> list)
          for (final p in list)
            if (p is Map && '${p['id'] ?? ''}'.isNotEmpty)
              ThemePaletteOption.fromJson(map(p)),
      ],
      ui: ThemeUiSpec.fromJson(map(json['ui'])),
      bridges: ThemeBridges.fromJson(map(json['bridges'])),
    );
  }

  /// What keeps this from being a theme at all; null when nothing does.
  /// Values outside the standards are no error, see [ThemeResolver].
  String? validate() {
    if (meta.id.trim().isEmpty) return appL10n.metaIdRequired;
    if (meta.name.trim().isEmpty) return appL10n.metaNameRequired;
    if (encode().length > themePackMaxBytes) {
      return appL10n.themePackExceedsBytes(themePackMaxBytes);
    }
    return null;
  }
}

@immutable
class ThemePackMeta {
  const ThemePackMeta({
    required this.id,
    required this.name,
    this.description = '',
    this.author = '',
    this.previewColors = const [],
    this.minAppVersion = '',
    this.builtin = false,
  });

  final String id;
  final String name;
  final String description;
  final String author;
  final List<Color> previewColors;
  final String minAppVersion;
  final bool builtin;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        if (author.isNotEmpty) 'author': author,
        if (previewColors.isNotEmpty)
          'preview_colors': previewColors.map(colorToHex).toList(),
        if (minAppVersion.isNotEmpty) 'min_app_version': minAppVersion,
        if (builtin) 'builtin': true,
      };

  factory ThemePackMeta.fromJson(Map<String, dynamic> json) => ThemePackMeta(
        id: '${json['id'] ?? ''}',
        name: '${json['name'] ?? ''}',
        description: '${json['description'] ?? ''}',
        author: '${json['author'] ?? ''}',
        previewColors: parseColorList(json['preview_colors']),
        minAppVersion: '${json['min_app_version'] ?? ''}',
        builtin: json['builtin'] == true,
      );
}

@immutable
class ThemeBridges {
  const ThemeBridges({
    this.elpian = const {},
    this.agui = const {},
    this.viz = const {},
  });

  final Map<String, String> elpian;
  final Map<String, String> agui;
  final Map<String, String> viz;

  bool get isEmpty => elpian.isEmpty && agui.isEmpty && viz.isEmpty;

  Map<String, dynamic> toJson() => {
        if (elpian.isNotEmpty) 'elpian': elpian,
        if (agui.isNotEmpty) 'agui': agui,
        if (viz.isNotEmpty) 'viz': viz,
      };

  factory ThemeBridges.fromJson(Map<String, dynamic> json) => ThemeBridges(
        elpian: _stringMap(json['elpian']),
        agui: _stringMap(json['agui']),
        viz: _stringMap(json['viz']),
      );

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    return {for (final e in raw.entries) '${e.key}': '${e.value}'};
  }
}
