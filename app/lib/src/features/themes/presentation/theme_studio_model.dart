import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/customization/design_styles.dart';
import '../../../design/customization/props/props.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/customization/theme_resolver.dart';
import '../../../design/standards/guard.dart';

/// Where a change of the theme counts.
enum StudioScope {
  all('Everywhere', 'همه‌جا'),
  light('Light', 'روشن', brightness: Brightness.light),
  dark('Dark', 'تیره', brightness: Brightness.dark),
  phone('Phone', 'گوشی', window: WindowKind.phone),
  tablet('Tablet', 'تبلت', window: WindowKind.tablet),
  desktop('Desktop', 'دسکتاپ', window: WindowKind.desktop);

  const StudioScope(this.en, this.fa, {this.brightness, this.window});
  final String en;
  final String fa;
  final Brightness? brightness;
  final WindowKind? window;
  String get label => inLanguage(en, fa);
}

/// The theme being made in the studio: what it changes, what the standards
/// say about it, and its file.
class ThemeStudioModel extends ChangeNotifier {
  ThemeStudioModel({required String name, required this.brightness})
    : _name = name {
    startFrom(DefaultThemePacks.defaultPack);
  }

  /// The light the app is in, for the values that differ between the two.
  final Brightness brightness;

  late ThemePack _draft;
  ThemePack get draft => _draft;

  /// The built-in theme it started from.
  String get baseId => _baseId;
  String _baseId = '';

  String _name;
  String _description = '';

  StudioScope get scope => _scope;
  StudioScope _scope = StudioScope.all;
  set scope(StudioScope value) {
    _scope = value;
    _style = null;
    notifyListeners();
  }

  /// Why the draft can't be used as it is; null when it can.
  String? get error => _error;
  String? _error;
  set error(String? value) {
    _error = value;
    notifyListeners();
  }

  set name(String value) => _name = value;
  set description(String value) => _description = value;
  String get description => _description;

  void startFrom(ThemePack pack) {
    _baseId = pack.id;
    _description = pack.meta.description;
    _change(
      pack.copyWith(
        meta: ThemePackMeta(
          id: 'user.${DateTime.now().millisecondsSinceEpoch}',
          name: pack.meta.name,
          author: 'you',
          previewColors: pack.meta.previewColors,
        ),
      ),
    );
  }

  /// Takes on the shapes, sizes and spacing of a well known design language;
  /// the colours stay.
  void useStyle(String name) => _change(
    _draft.copyWith(
      changes: _draft.changes
          .where((path) => !DesignStyles.isShape(path))
          .merge(DesignStyles.of(name)),
    ),
  );

  /// The finished design in the light and on the window of the scope.
  AppStyle get style => _style ??= ThemeResolver.resolve(
    _draft,
    _scope.brightness ?? brightness,
    window: _scope.window ?? WindowKind.phone,
  );
  AppStyle? _style;

  /// Whether the theme itself says something about [prop] in this scope.
  bool changes(Prop<Object?> prop) => _draft.changes
      .listOf(only: _scope.brightness, on: _scope.window)
      .containsKey(prop.path);

  void set<T>(Prop<T> prop, T value) => _put(prop.path, prop.write(value));

  /// Back to what it is without this change.
  void reset(Prop<Object?> prop) => _put(prop.path, null);

  void _put(String path, Object? value) => _change(
    _draft.copyWith(
      changes: _draft.changes.put(
        path,
        value,
        only: _scope.brightness,
        on: _scope.window,
      ),
    ),
  );

  void setPage(String slot, {required bool shown}) => _change(
    _draft.copyWith(
      ui: _draft.ui.copyWith(
        disabled: {
          for (final s in _draft.ui.disabled)
            if (s != slot) s,
          if (!shown) slot,
        },
      ),
    ),
  );

  /// What the standards changed about the theme, in either light and on every
  /// window, each once.
  List<Finding> get findings => _findings ??= _find();
  List<Finding>? _findings;

  List<Finding> _find() {
    final seen = <String>{};
    return [
      for (final b in Brightness.values.reversed)
        for (final w in WindowKind.values)
          if (w == WindowKind.phone || _draft.changes.windows[w] != null)
            for (final f in ThemeResolver.resolve(
              _draft,
              b,
              window: w,
            ).findings)
              if (seen.add(f.name)) f,
    ];
  }

  String get json => const JsonEncoder.withIndent('  ').convert(_draft.toJson());

  /// Whether [raw] was a theme; it is the draft then.
  bool loadJson(String raw) {
    try {
      final pack = ThemePack.decode(raw);
      final wrong = pack.validate();
      if (wrong == null) {
        _change(pack);
        return true;
      }
      error = wrong;
    } catch (e) {
      error = '$e';
    }
    return false;
  }

  /// The draft under its name, ready to be put on or stored; null, with
  /// [error], when it is none yet.
  ThemePack? finished() {
    final meta = _draft.meta, name = _name.trim();
    final pack = _draft.copyWith(
      meta: ThemePackMeta(
        id: meta.id.startsWith('builtin.')
            ? 'user.${DateTime.now().millisecondsSinceEpoch}'
            : meta.id,
        name: name.isEmpty ? meta.name : name,
        description: _description.trim(),
        author: meta.author.isEmpty ? 'you' : meta.author,
        previewColors: [
          for (final b in Brightness.values.reversed)
            ThemeResolver.resolve(_draft, b).palette.accent,
        ],
      ),
    );
    final wrong = pack.validate();
    if (wrong != null) error = wrong;
    return wrong == null ? pack : null;
  }

  void _change(ThemePack next) {
    _draft = next;
    _error = null;
    _style = null;
    _findings = null;
    notifyListeners();
  }
}
