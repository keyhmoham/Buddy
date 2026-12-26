import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';
import '../customization/theme_pack.dart';
import '../tokens/design_palette.dart';

/// Device theme: light, dark, or system, plus the active pack's palette.
///
/// Stored in [SharedPreferences], the app's local cache. That plugin writes
/// to the platform store on Android, iOS, macOS, Windows, and Linux, and to
/// `localStorage` on the web, so the choice survives a restart everywhere.
class AppSettingsController extends ChangeNotifier {
  static const storageKey = 'buddy.theme';

  /// The accent of the app's own design.
  static const defaultAccent = DesignPalette.standardAccent;

  ThemeMode themeMode = ThemeMode.system;
  Color accent = defaultAccent;
  /// Empty until the user picks a pack palette (or restore finds one).
  String paletteId = '';

  /// The language the person chose; null follows the device's.
  Locale? locale;

  bool _dirty = false;
  Future<void>? _save;

  /// Reads the cached theme. A missing or unreadable entry keeps the defaults.
  /// A change made in this session is left as the user set it.
  Future<void> restore() async {
    final epoch = _epoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _epoch) return;
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final mode = _mode(decoded['mode']);
      final color = _color(decoded['accent']);
      final palette = decoded['palette'];
      final chosen = AppLocales.fromCode(decoded['locale']);
      var changed = false;
      if (chosen != locale) {
        locale = chosen;
        changed = true;
      }
      if (mode != null && mode != themeMode) {
        themeMode = mode;
        changed = true;
      }
      if (color != null && color != accent) {
        accent = color;
        changed = true;
      }
      if (palette is String && palette.isNotEmpty && palette != paletteId) {
        paletteId = palette;
        changed = true;
      }
      if (changed && epoch == _epoch) notifyListeners();
    } catch (_) {}
  }

  int _epoch = 0;

  void setThemeMode(ThemeMode value) {
    if (themeMode == value) return;
    themeMode = value;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  /// Switches the app's language (null: follow the device). Everything that
  /// reads the locale, text direction included, rebuilds.
  void setLocale(Locale? value) {
    if (locale == value) return;
    locale = value;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  /// Apply a preference loaded from session metadata without marking dirty
  /// for an immediate re-upload (caller still may schedule a push).
  void hydrateThemeMode(ThemeMode value) {
    if (themeMode == value) return;
    themeMode = value;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  void hydrateAccent(Color value) {
    if (accent == value) return;
    accent = value;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  void hydratePalette({required String paletteId, required Color accent}) {
    if (this.paletteId == paletteId && this.accent == accent) return;
    this.paletteId = paletteId;
    this.accent = accent;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  /// Selects a palette option proposed by the active theme pack.
  void setPalette(ThemePaletteOption option) {
    if (paletteId == option.id && accent.toARGB32() == option.accent.toARGB32()) {
      return;
    }
    paletteId = option.id;
    accent = option.accent;
    _epoch++;
    notifyListeners();
    _scheduleSave();
  }

  /// The theme the accent was fitted to, by its id and the accent it starts
  /// with.
  (String, ThemePaletteOption)? _fitted;

  /// Fits the accent to [pack]. One that came with the last theme gives way to
  /// that of the new one. One the person picked stays, unless they put on a
  /// theme somebody made: its colour is part of it.
  void syncPaletteToPack(ThemePack pack) {
    final own = pack.defaultPalette, last = _fitted;
    final another =
        last != null && (last.$1 != pack.id || last.$2.accent != own.accent);
    final picked = paletteId.isEmpty
        ? accent != defaultAccent
        : last == null || paletteId != last.$2.id;
    _fitted = (pack.id, own);
    setPalette(
      picked && (pack.meta.builtin || !another)
          ? pack.resolvePalette(paletteId: paletteId, accent: accent)
          : own,
    );
  }

  /// Completes once the latest theme settings have been written to cache.
  Future<void> flush() => _save ?? Future<void>.value();

  void _scheduleSave() {
    _dirty = true;
    _save ??= _flush();
  }

  Future<void> _flush() async {
    try {
      while (_dirty) {
        _dirty = false;
        final mode = themeMode;
        final color = accent;
        final palette = paletteId;
        final language = locale?.languageCode;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            storageKey,
            jsonEncode({
              'mode': mode.name,
              'accent': color.toARGB32().toRadixString(16).padLeft(8, '0'),
              'palette': palette,
              if (language != null) 'locale': language,
            }),
          );
        } catch (_) {
          return;
        }
      }
    } finally {
      _save = null;
      if (_dirty) _save = _flush();
    }
  }

  static ThemeMode? _mode(Object? raw) {
    if (raw is! String) return null;
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return null;
  }

  static Color? _color(Object? raw) {
    if (raw is! String) return null;
    final hex = raw.startsWith('#') ? raw.substring(1) : raw;
    if (hex.length != 6 && hex.length != 8) return null;
    final value = int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16);
    if (value == null) return null;
    return Color(value);
  }
}

class AppSettingsScope extends InheritedNotifier<AppSettingsController> {
  const AppSettingsScope({
    super.key,
    required AppSettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppSettingsController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppSettingsScope>();
    assert(scope != null, 'No AppSettingsScope found');
    return scope!.notifier!;
  }

  /// Null when the tree has no settings (tests, isolated previews).
  static AppSettingsController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppSettingsScope>()
        ?.notifier;
  }
}
