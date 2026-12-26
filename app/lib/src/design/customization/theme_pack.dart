
import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../standards/rule.dart';
import 'accents.dart';
import 'color_codec.dart';
import 'props/props.dart';
import 'theme_changes.dart';
import 'theme_palette.dart';
import 'theme_ui_spec.dart';

export 'accents.dart';
export 'color_codec.dart';
export 'theme_changes.dart';
export 'theme_palette.dart';

/// A theme: a named package of changes to the design of the app.
///
/// An empty package is the app's own design. Everything a theme says is in
/// [changes], one prop at a time; [accent] is the colour it starts with, and
/// [ui] what it draws itself in the places the app leaves open.
@immutable
class ThemePack {
  const ThemePack({
    required this.meta,
    this.changes = const ThemeChanges(),
    this.accent = '',
    this.palettes = const [],
    this.ui = const ThemeUiSpec(),
    this.bridges = const ThemeBridges(),
  });

  final ThemePackMeta meta;
  final ThemeChanges changes;

  /// The id of the shared accent it starts with ([Accents]).
  final String accent;

  /// Accents of its own, offered before the shared ones.
  final List<ThemePaletteOption> palettes;
  final ThemeUiSpec ui;
  final ThemeBridges bridges;

  String get id => meta.id;

  /// The accents to choose from: those the theme brings itself, then the ones
  /// every theme offers.
  List<ThemePaletteOption> get selectablePalettes {
    final own = _own;
    return [
      ...own,
      for (final o in Accents.all)
        if (!own.any((mine) => mine.id == o.id)) o,
    ];
  }

  /// The accents of the theme alone: the ones it lists, or the one it is
  /// drawn with.
  List<ThemePaletteOption> get _own {
    if (palettes.isNotEmpty) return palettes;
    Color? drawnIn(Brightness b) => ColorRule.parseHex(
      '${changes.forBrightness(b)[ColorProps.accent.path] ?? changes.all[ColorProps.accent.path]}',
    );
    final light = drawnIn(Brightness.light), dark = drawnIn(Brightness.dark);
    final shared = Accents.byId(accent) ?? Accents.byId(Accents.standard)!;
    return [
      if (light != null || dark != null)
        ThemePaletteOption(
          id: 'default',
          label: appL10n.defaultLabel,
          accent: light ?? shared.accent,
          accentDark: dark ?? shared.accentDark,
        ),
    ];
  }

  /// The accent the theme starts with.
  ThemePaletteOption get defaultPalette =>
      _own.firstOrNull ??
      Accents.byId(accent) ??
      Accents.byId(Accents.standard)!;

  /// The accent to use: the one chosen by its id, else the offered one that
  /// is closest to its colour, else the theme's own.
  ThemePaletteOption resolvePalette({String? paletteId, Color? accent}) {
    for (final o in selectablePalettes) {
      if (o.id == paletteId) return o;
    }
    return accent == null ? defaultPalette : Accents.nearest(accent);
  }

  ThemePack copyWith({
    ThemePackMeta? meta,
    ThemeChanges? changes,
    String? accent,
    List<ThemePaletteOption>? palettes,
    ThemeUiSpec? ui,
    ThemeBridges? bridges,
  }) => ThemePack(
    meta: meta ?? this.meta,
    changes: changes ?? this.changes,
    accent: accent ?? this.accent,
    palettes: palettes ?? this.palettes,
    ui: ui ?? this.ui,
    bridges: bridges ?? this.bridges,
  );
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
