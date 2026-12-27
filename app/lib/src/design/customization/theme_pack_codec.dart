import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import 'app_style.dart';
import 'theme_pack.dart';
import 'theme_pack_v1.dart';
import 'theme_ui_spec.dart';

const themePackSchema = 'decillion.theme/v1';
const themePackMaxBytes = 512 * 1024;

/// Reads a theme from its file.
abstract final class ThemePackCodec {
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
      accent: '${json['accent'] ?? ''}',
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
}

/// Writes a theme to its file.
extension ThemePackJson on ThemePack {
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
      if (accent.isNotEmpty) 'accent': accent,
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
