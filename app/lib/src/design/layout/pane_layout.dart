import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the person arranged on the desktop panes, kept on this device:
/// each resizable pane's width, which side a desk sits on, and whether a
/// list or feed pane is hidden.
///
/// Values are addressed by the same `storageKey` a [SplitPane] is given
/// (`desk.room`, `home.feed`, …), so every pane pair remembers its own
/// arrangement. Stored in [SharedPreferences], like the theme.
class PaneLayout extends ChangeNotifier {
  PaneLayout._();

  /// A store that never touches the device, for tests.
  @visibleForTesting
  PaneLayout.memory() : _persist = false;

  static final PaneLayout instance = PaneLayout._();

  static const storageKey = 'buddy.panes';

  final Map<String, double> _widths = {};
  final Map<String, bool> _flags = {};
  bool _persist = true;
  bool _loaded = false;
  Future<void>? _loading;
  Future<void>? _save;

  /// Loads the saved arrangement. Safe to call more than once; whatever the
  /// person changed before it finished is kept.
  static Future<void> restore() => instance.load();

  Future<void> load() {
    if (!_persist || _loaded) return Future.value();
    return _loading ??= _read();
  }

  Future<void> _read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      var changed = false;
      final widths = decoded['widths'];
      if (widths is Map) {
        widths.forEach((key, value) {
          if (key is String && value is num && !_widths.containsKey(key)) {
            _widths[key] = value.toDouble();
            changed = true;
          }
        });
      }
      final flags = decoded['flags'];
      if (flags is Map) {
        flags.forEach((key, value) {
          if (key is String && value is bool && !_flags.containsKey(key)) {
            _flags[key] = value;
            changed = true;
          }
        });
      }
      if (changed) notifyListeners();
    } catch (_) {
      // No device store here: the arrangement lasts for this session.
    } finally {
      _loaded = true;
    }
  }

  /// The width the person dragged [key] to, if they did.
  double? width(String key) => _widths[key];

  /// Sets [key]'s width. A drag passes `save: false` and saves once, when it
  /// ends. `null` forgets the width, back to the pane's default.
  void setWidth(String key, double? value, {bool save = true}) {
    if (value == null) {
      if (_widths.remove(key) == null) return;
    } else {
      if (_widths[key] == value) return;
      _widths[key] = value;
    }
    notifyListeners();
    if (save) this.save();
  }

  /// Forgets every arrangement (and, on the device, nothing: only memory).
  @visibleForTesting
  void reset() {
    _widths.clear();
    _flags.clear();
    notifyListeners();
  }

  bool flag(String key) => _flags[key] ?? false;

  void setFlag(String key, bool value) {
    if (flag(key) == value) return;
    _flags[key] = value;
    notifyListeners();
    save();
  }

  /// Whether the pane stored under [key] is hidden.
  bool hidden(String key) => flag('$key.hidden');

  /// Whether the pane pair under [key] has traded places.
  bool swapped(String key) => flag('$key.swapped');

  void save() {
    if (!_persist) return;
    _save = (_save ?? Future.value()).then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          storageKey,
          jsonEncode({'widths': _widths, 'flags': _flags}),
        );
      } catch (_) {}
    });
  }
}
