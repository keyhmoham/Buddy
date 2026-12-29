import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/providers.dart';
import '../../../domain/models/found_at.dart';

/// How far the person got in the stories of each account they opened (ms, by [storyKey]). It is kept on this device only:
/// no network is told that a story was looked at, so none of them can say what was seen here.
final storiesSeenProvider = NotifierProvider<StoriesSeen, Map<String, int>>(StoriesSeen.new);

String storyKey(FoundAt f) => '${f.source.key}|${f.hit.id}';

class StoriesSeen extends Notifier<Map<String, int>> {
  /// A story is gone after a day, so what was seen of older ones need not be kept.
  static const _keep = Duration(days: 2);
  String _name = '';

  @override
  Map<String, int> build() {
    _name = 'buddy.stories.seen.${ref.watch(accountIdProvider)}';
    unawaited(_restore(_name));
    return const {};
  }

  Future<void> _restore(String name) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(name);
      if (raw == null || !ref.mounted || name != _name) return;
      final from = DateTime.now().subtract(_keep).millisecondsSinceEpoch;
      state = {
        for (final MapEntry(:key, :value) in (jsonDecode(raw) as Map).entries)
          if (value is int && value > from) '$key': value,
        ...state,
      };
    } catch (_) {
      // Rings show as new again.
    }
  }

  /// The person saw what [f] holds up to [at].
  Future<void> saw(FoundAt f, int at) async {
    final key = storyKey(f);
    if (at <= (state[key] ?? 0)) return;
    state = {...state, key: at};
    try {
      await (await SharedPreferences.getInstance()).setString(_name, jsonEncode(state));
    } catch (_) {
      // It is remembered until the app closes.
    }
  }
}

/// Whether [f] holds something the person has seen neither at the network nor here.
bool isFresh(FoundAt f, Map<String, int> seen) {
  if (!f.hit.fresh) return false;
  final got = seen[storyKey(f)];
  return got == null || f.hit.at > got;
}
