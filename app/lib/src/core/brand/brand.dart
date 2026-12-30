import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_locales.dart';

/// The platform's name as the node says it (the node's DECILLION_BRAND_NAME).
///
/// Wherever the app names the platform it says [shown], never a literal: the
/// strings in the .arb files take it as `{brand}`, a text kept in code goes
/// through [say]. The last answer is kept on the device so the first screen
/// of the next launch already says it, and a node that has no such setting
/// (an older one) leaves the default. test/brand_guard_test.dart fails when a
/// new literal names the platform.
abstract final class Brand {
  static const defaultName = 'Decillion';
  static const _key = 'tooti.brand';

  static String name = defaultName;
  static String agent = 'decillion';
  static String handle = 'decillion';

  /// Told when the name changes, so the app can redraw once.
  static final ValueNotifier<String> changes = ValueNotifier<String>(defaultName);

  /// The name, for the language being shown (the default is written «دسیلیون» in Persian).
  static String get shown => name == defaultName && AppLocales.current.languageCode == 'fa' ? 'دسیلیون' : name;

  /// [text] with the platform's name (Latin or Persian) put where the default stands.
  static String say(String text) {
    if (name == defaultName) return text;
    return text.replaceAll(RegExp(r'\bDecillion\b'), name).replaceAll('دسیلیون', name);
  }

  /// Reads what the last launch kept. Never throws.
  static Future<void> restore([SharedPreferences? given]) async {
    try {
      final raw = (given ?? await SharedPreferences.getInstance()).getString(_key);
      if (raw != null) apply(jsonDecode(raw), keep: false);
    } catch (_) {
      // Nothing kept yet, or unreadable: the default stays.
    }
  }

  /// Takes the node's answer `{name, agent, handle}`; anything else is ignored.
  static Future<void> apply(Object? answer, {bool keep = true}) async {
    if (answer is! Map) return;
    final fresh = '${answer['name'] ?? ''}'.trim();
    if (fresh.isEmpty) return;
    name = fresh;
    final a = '${answer['agent'] ?? ''}'.trim();
    final h = '${answer['handle'] ?? ''}'.trim();
    agent = a.isEmpty ? fresh.toLowerCase() : a;
    handle = h.isEmpty ? agent : h;
    if (keep) {
      try {
        await (await SharedPreferences.getInstance()).setString(
          _key,
          jsonEncode({'name': name, 'agent': agent, 'handle': handle}),
        );
      } catch (_) {}
    }
    if (changes.value != name) changes.value = name;
  }

  /// For tests: back to the default.
  @visibleForTesting
  static void reset() {
    name = defaultName;
    agent = 'decillion';
    handle = 'decillion';
    changes.value = defaultName;
  }
}
