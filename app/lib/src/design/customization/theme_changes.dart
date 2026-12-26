import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import 'prop.dart';

/// The windows a theme can treat differently.
enum WindowKind {
  phone,
  tablet,
  desktop;

  static WindowKind ofWidth(double width) => width < Breakpoints.compact
      ? phone
      : width < Breakpoints.expanded
      ? tablet
      : desktop;
}

/// What a theme changes about the design: prop by prop, for everything or
/// only in light, in dark or on one kind of window.
///
/// The values are kept as they were written. They are held to the standards
/// when the theme is put on, so a theme made for a later version of the app
/// keeps what this one does not know.
@immutable
class ThemeChanges {
  const ThemeChanges({
    this.all = const {},
    this.light = const {},
    this.dark = const {},
    this.windows = const {},
  });

  factory ThemeChanges.of(
    List<Change> all, {
    List<Change> light = const [],
    List<Change> dark = const [],
    Map<WindowKind, List<Change>> windows = const {},
  }) => ThemeChanges(
    all: _map(all),
    light: _map(light),
    dark: _map(dark),
    windows: {for (final e in windows.entries) e.key: _map(e.value)},
  );

  factory ThemeChanges.fromJson(Map<String, dynamic> json) => ThemeChanges(
    all: _read(json['all']),
    light: _read(json['light']),
    dark: _read(json['dark']),
    windows: {
      for (final w in WindowKind.values)
        if (_read(json[w.name]) case final m when m.isNotEmpty) w: m,
    },
  );

  static const version = 2;

  final Map<String, Object?> all;
  final Map<String, Object?> light;
  final Map<String, Object?> dark;
  final Map<WindowKind, Map<String, Object?>> windows;

  bool get isEmpty => length == 0;

  /// Everything that counts in this light and on this window; what is said
  /// for the light wins over what is said for the window, and both over what
  /// is said for all.
  Map<String, Object?> at(Brightness brightness, WindowKind window) => {
    ...all,
    ...?windows[window],
    ...forBrightness(brightness),
  };

  Map<String, Object?> forBrightness(Brightness b) =>
      b == Brightness.dark ? dark : light;

  /// [other] over this one.
  ThemeChanges merge(ThemeChanges other) => ThemeChanges(
    all: {...all, ...other.all},
    light: {...light, ...other.light},
    dark: {...dark, ...other.dark},
    windows: {
      for (final w in WindowKind.values)
        if (windows[w] != null || other.windows[w] != null)
          w: {...?windows[w], ...?other.windows[w]},
    },
  );

  /// The list that counts only in the light of [only] or [on] one kind of
  /// window; the one for everything without either.
  Map<String, Object?> listOf({Brightness? only, WindowKind? on}) =>
      only != null
      ? forBrightness(only)
      : on != null
      ? windows[on] ?? const {}
      : all;

  /// This with [path] set to [value] in the list of [listOf], or taken out of
  /// it when [value] is null.
  ThemeChanges put(
    String path,
    Object? value, {
    Brightness? only,
    WindowKind? on,
  }) {
    final next = {
      for (final e in listOf(only: only, on: on).entries)
        if (e.key != path) e.key: e.value,
      path: ?value,
    };
    final here = only == null && on == null;
    return ThemeChanges(
      all: here ? next : all,
      light: only == Brightness.light ? next : light,
      dark: only == Brightness.dark ? next : dark,
      windows: only != null || on == null
          ? windows
          : {
              ...windows,
              on: next,
            },
    );
  }

  /// Only the changes [keep] says yes to.
  ThemeChanges where(bool Function(String path) keep) {
    Map<String, Object?> pick(Map<String, Object?> m) => {
      for (final e in m.entries)
        if (keep(e.key)) e.key: e.value,
    };
    return ThemeChanges(
      all: pick(all),
      light: pick(light),
      dark: pick(dark),
      windows: {for (final e in windows.entries) e.key: pick(e.value)},
    );
  }

  /// How many changes there are.
  int get length =>
      all.length +
      light.length +
      dark.length +
      windows.values.fold(0, (n, m) => n + m.length);

  Map<String, dynamic> toJson() => {
    'version': version,
    if (all.isNotEmpty) 'all': all,
    if (light.isNotEmpty) 'light': light,
    if (dark.isNotEmpty) 'dark': dark,
    for (final e in windows.entries)
      if (e.value.isNotEmpty) e.key.name: e.value,
  };

  static Map<String, Object?> _map(List<Change> changes) => {
    for (final c in changes) c.path: c.value,
  };

  static Map<String, Object?> _read(Object? raw) => raw is Map
      ? {for (final e in raw.entries) '${e.key}': e.value as Object?}
      : const {};
}
