import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';

/// What the person chose in the settings, kept with their account, and the
/// name they show.
final myPreferencesProvider = AsyncNotifierProvider.autoDispose<MyPreferences, ({String name, Map<String, dynamic> chosen})>(
  MyPreferences.new,
);

class MyPreferences extends AsyncNotifier<({String name, Map<String, dynamic> chosen})> {
  @override
  Future<({String name, Map<String, dynamic> chosen})> build() async {
    ref.watch(accountIdProvider);
    final profile = asJsonMap((await ref.watch(buddyServiceProvider).fetchMyMetadata())['profile']);
    return (name: '${profile['displayName'] ?? ''}'.trim(), chosen: asJsonMap(profile['preferences']));
  }

  /// Shows a choice at once and keeps it; a failure puts back what was there.
  Future<void> choose(String key, Object value) async {
    final before = state.value;
    final now = before ?? (name: '', chosen: const <String, dynamic>{});
    state = AsyncData((name: now.name, chosen: {...now.chosen, key: value}));
    try {
      await ref.read(buddyServiceProvider).updateMetadata([
        {'op': 'set', 'path': 'profile/preferences/$key', 'value': value},
      ]);
    } catch (_) {
      if (ref.mounted) state = AsyncData((name: now.name, chosen: before?.chosen ?? const {}));
      rethrow;
    }
  }
}
