// This is the one file that may still say the app's old name. The app was
// called "Buddy" before it was "Tooti"; people who already have it signed in
// keep their session, theme, panes and other small settings because they are
// copied here, once, from the old keys to the new ones.
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _oldPrefix = 'buddy.';
const _newPrefix = 'tooti.';

/// Copies every saved setting named `buddy.*` to `tooti.*` (unless the new one
/// already exists) and removes the old one. Safe to run on every start.
///
/// Not carried over: the encrypted offline cache. It is only a copy of what
/// the node holds, so it fills again on first use.
Future<void> migrateLegacyAppName([SharedPreferences? given]) async {
  try {
    final prefs = given ?? await SharedPreferences.getInstance();
    for (final old in prefs.getKeys().where((k) => k.startsWith(_oldPrefix)).toList()) {
      final value = prefs.get(old);
      final fresh = _newPrefix + old.substring(_oldPrefix.length);
      if (!prefs.containsKey(fresh)) {
        if (value is String) {
          await prefs.setString(fresh, value);
        } else if (value is bool) {
          await prefs.setBool(fresh, value);
        } else if (value is int) {
          await prefs.setInt(fresh, value);
        } else if (value is double) {
          await prefs.setDouble(fresh, value);
        } else if (value is List<String>) {
          await prefs.setStringList(fresh, value);
        }
      }
      await prefs.remove(old);
    }
  } catch (e) {
    // A failed copy must never stop the app from starting.
    debugPrint('Settings from the old name were not carried over: $e');
  }
}
