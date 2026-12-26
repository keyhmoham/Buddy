import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/default_theme_packs.dart';
import '../../../../design/customization/design_styles.dart';
import '../../../../design/customization/props/props.dart';
import '../../../../design/customization/theme_pack.dart';
import '../../../../design/customization/theme_pack_codec.dart';
import '../../../../design/standards/guard.dart';
import '../../data/theme_draft_store.dart';
import '../../domain/studio_part.dart';
import '../../domain/studio_scope.dart';
import '../../domain/theme_dial.dart';

/// The theme being made in the studio: what it changes, the way back from
/// each step, what the standards say about it, and its file.
class ThemeStudioModel extends ChangeNotifier {
  ThemeStudioModel({
    required String name,
    required this.brightness,
    this.store,
    Random? random,
  }) : _name = name,
       _random = random ?? Random() {
    _draft = _fresh(DefaultThemePacks.defaultPack);
  }

  /// The light the app is in, for the values that differ between the two.
  final Brightness brightness;

  /// Where the unfinished theme is kept; null keeps it nowhere.
  final ThemeDraftStore? store;
  final Random _random;

  late ThemePack _draft;
  ThemePack get draft => _draft;

  /// The built-in theme it started from, and that theme itself.
  String get baseId => _baseId;
  String _baseId = DefaultThemePacks.defaultPackId;
  ThemePack get base => DefaultThemePacks.byId(_baseId);

  String get name => _name;
  String _name;
  set name(String value) {
    _name = value;
    notifyListeners();
  }

  String description = '';

  /// Where changes count, and what the picture shows.
  StudioScope get scope => _scope;
  StudioScope _scope = StudioScope.all;
  set scope(StudioScope value) {
    _scope = value;
    _style = null;
    notifyListeners();
  }

  /// The part of the picture whose props are open.
  StudioPart? get part => _part;
  StudioPart? _part;
  set part(StudioPart? value) {
    _part = value;
    notifyListeners();
  }

  /// Why the draft can't be used as it is; null when it can.
  String? get error => _error;
  String? _error;
  set error(String? value) {
    _error = value;
    notifyListeners();
  }

  // -- The way back ---------------------------------------------------------

  static const _most = 60;
  final _undo = <(ThemePack, String)>[], _redo = <(ThemePack, String)>[];

  /// What is being dragged: all of one drag is one step.
  String? _live;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() => _travel(_undo, _redo);
  void redo() => _travel(_redo, _undo);

  void _travel(List<(ThemePack, String)> from, List<(ThemePack, String)> to) {
    if (from.isEmpty) return;
    to.add((_draft, _baseId));
    final (pack, base) = from.removeLast();
    _baseId = base;
    _live = null;
    _show(pack);
  }

  /// The finger is up: the next change is a step of its own.
  void settle() => _live = null;

  // -- Changes --------------------------------------------------------------

  static ThemePack _fresh(ThemePack pack) => pack.copyWith(
    meta: ThemePackMeta(
      id: 'user.${DateTime.now().millisecondsSinceEpoch}',
      name: pack.meta.name,
      author: 'you',
      previewColors: pack.meta.previewColors,
    ),
  );

  void startFrom(ThemePack pack) => _change(_fresh(pack), base: pack.id);

  /// Takes on the shapes, sizes and spacing of a well known design language;
  /// the colours stay.
  void useStyle(String name) => _change(
    _draft.copyWith(
      changes: _draft.changes
          .where((path) => !DesignStyles.isShape(path))
          .merge(DesignStyles.of(name)),
    ),
  );

  /// Whether the theme has exactly the shapes of [name].
  bool hasStyle(String name) => _same(
    _draft.changes.where(DesignStyles.isShape),
    DesignStyles.of(name),
  );

  /// Whether the theme still is [pack], but for its accent.
  bool isAs(ThemePack pack) =>
      _baseId == pack.id && _same(_draft.changes, pack.changes);

  static bool _same(ThemeChanges a, ThemeChanges b) =>
      jsonEncode(_sorted(a.toJson())) == jsonEncode(_sorted(b.toJson()));

  static Object? _sorted(Object? v) => v is Map
      ? {
          for (final k in [...v.keys]..sort((a, b) => '$a'.compareTo('$b')))
            '$k': _sorted(v[k]),
        }
      : v;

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

  /// Sets one prop. With [live] it is still being dragged: see [settle].
  void set<T>(Prop<T> prop, T value, {bool live = false}) =>
      _put({prop.path: prop.write(value)}, live: live ? prop.path : null);

  /// Back to what it is without this change.
  void reset(Prop<Object?> prop) => _put({prop.path: null});

  void _put(Map<String, Object?> values, {String? live}) => _change(
    _draft.copyWith(changes: _with(_draft.changes, values)),
    live: live,
  );

  ThemeChanges _with(ThemeChanges changes, Map<String, Object?> values) {
    var next = changes;
    for (final e in values.entries) {
      next = next.put(
        e.key,
        e.value,
        only: _scope.brightness,
        on: _scope.window,
      );
    }
    return next;
  }

  /// Turns dials to where they are put, all in one step while the finger is
  /// down.
  void turn(Map<ThemeDial, double> dials) => _put({
    for (final d in dials.entries)
      for (final e in d.key.at(d.value).entries)
        e.key.path: e.value == null ? null : e.key.rule.settle(e.value),
  }, live: dials.keys.map((d) => d.name).join('+'));

  /// The accent in use, when it is one of those every theme offers.
  String? get accentId {
    final now = style.palette.accent, b = style.brightness;
    if (_draft.changes.at(b, WindowKind.phone)[ColorProps.accent.path]
        case final Object own) {
      return Accents.all
          .where((o) => ColorProps.accent.write(o.forBrightness(b).accent) == own)
          .firstOrNull
          ?.id;
    }
    return _draft.palettes.isEmpty
        ? (Accents.byId(_draft.accent)?.id ?? Accents.standard)
        : Accents.all.where((o) => o.accent == now).firstOrNull?.id;
  }

  /// Draws the theme in [option]: everywhere, or only in the light of the
  /// scope.
  void useAccent(ThemePaletteOption option) {
    if (_scope.brightness case final b?) {
      return set(ColorProps.accent, option.forBrightness(b).accent);
    }
    _change(
      _draft.copyWith(
        accent: option.id,
        palettes: const [],
        changes: _draft.changes.where((p) => p != ColorProps.accent.path),
      ),
    );
  }

  /// Draws the theme in the main colour of a picture. The picture stays on
  /// the device.
  Future<void> useColourOf(ImageProvider picture) async {
    try {
      final scheme = await ColorScheme.fromImageProvider(provider: picture);
      set(ColorProps.accent, scheme.primary);
    } catch (_) {
      error = inLanguage(
        'No colour could be read from this picture.',
        'رنگی از این تصویر خوانده نشد.',
      );
    }
  }

  /// A look nobody asked for: another accent, a known shape and the dials
  /// somewhere new. The standards hold it like any other.
  void surprise() {
    T one<T>(List<T> of) => of[_random.nextInt(of.length)];
    final other = [
      for (final o in Accents.all)
        if (o.id != accentId) o,
    ];
    var changes = DesignStyles.of(one(DesignStyles.names)).merge(
      ThemeChanges.of([
        ColorProps.recipe.to(one(PaletteRecipe.values)),
        ColorProps.tint.to((8 + _random.nextInt(20)) / 100),
        SurfaceProps.avatarFill.to(one(AvatarFill.values)),
      ]),
    );
    for (final dial in [ThemeDial.round, ThemeDial.room, ThemeDial.depth]) {
      for (final e in dial.at(_random.nextDouble()).entries) {
        changes = changes.put(
          e.key.path,
          e.value == null ? null : e.key.rule.settle(e.value),
        );
      }
    }
    _change(
      _draft.copyWith(
        accent: one(other).id,
        palettes: const [],
        changes: changes,
      ),
    );
  }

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

  // -- Standards ------------------------------------------------------------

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

  // -- Its file -------------------------------------------------------------

  String get json => const JsonEncoder.withIndent('  ').convert(_draft.toJson());

  /// Whether [raw] was a theme; it is the draft then.
  bool loadJson(String raw) {
    try {
      final pack = ThemePackCodec.decode(raw);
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

  /// Goes on with the theme that was left unfinished, if there is one.
  Future<void> resume() async {
    final file = await store?.read();
    if (file == null || _gone) return;
    try {
      final pack = ThemePackCodec.decode(file);
      if (pack.validate() != null) return;
      if (pack.meta.name.isNotEmpty) _name = pack.meta.name;
      description = pack.meta.description;
      _show(pack);
    } catch (_) {
      // Written by another version of the app: begin afresh.
    }
  }

  /// The draft under its name, ready to be put on or stored; null, with
  /// [error], when it is none yet.
  ThemePack? finished() {
    final pack = _named();
    final wrong = pack.validate();
    if (wrong != null) error = wrong;
    return wrong == null ? pack : null;
  }

  ThemePack _named() {
    final meta = _draft.meta, name = _name.trim();
    return _draft.copyWith(
      meta: ThemePackMeta(
        id: meta.id.startsWith('builtin.')
            ? 'user.${DateTime.now().millisecondsSinceEpoch}'
            : meta.id,
        name: name.isEmpty ? meta.name : name,
        description: description.trim(),
        author: meta.author.isEmpty ? 'you' : meta.author,
        previewColors: [
          for (final b in Brightness.values.reversed)
            ThemeResolver.resolve(_draft, b).palette.accent,
        ],
      ),
    );
  }

  /// It is stored: there is nothing unfinished any more.
  Future<void> done() async {
    _saving?.cancel();
    await store?.clear();
  }

  Timer? _saving;
  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    if (_saving?.isActive ?? false) {
      _saving!.cancel();
      unawaited(store?.write(_named().encode()));
    }
    super.dispose();
  }

  void _change(ThemePack next, {String? live, String? base}) {
    if (live == null || live != _live) {
      _undo.add((_draft, _baseId));
      if (_undo.length > _most) _undo.removeAt(0);
      _redo.clear();
    }
    _live = live;
    _baseId = base ?? _baseId;
    _show(next);
  }

  void _show(ThemePack next) {
    _draft = next;
    _error = null;
    _style = null;
    _findings = null;
    if (store case final store?) {
      _saving?.cancel();
      _saving = Timer(const Duration(milliseconds: 600), () {
        unawaited(store.write(_named().encode()));
      });
    }
    notifyListeners();
  }
}
