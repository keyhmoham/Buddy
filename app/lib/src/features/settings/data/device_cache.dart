import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

/// How many bytes this device keeps of the account so that it opens fast and
/// works offline: chats, lists, pictures, files.
final deviceCacheProvider = AsyncNotifierProvider.autoDispose<DeviceCache, int>(DeviceCache.new);

class DeviceCache extends AsyncNotifier<int> {
  @override
  Future<int> build() async => await ref.watch(apiClientProvider).cache?.size(ref.watch(accountIdProvider)) ?? 0;

  /// Forgets it. The sign-in and what was chosen for this device stay.
  Future<void> clear() async {
    await ref.read(apiClientProvider).cache?.empty(ref.read(accountIdProvider));
    if (ref.mounted) ref.invalidateSelf();
  }
}
