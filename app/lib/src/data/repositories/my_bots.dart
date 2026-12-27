import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live/live_event.dart';
import '../../domain/models/bot.dart';
import '../providers.dart';

/// The agents and apps the signed-in person made: read once for the whole app,
/// and again when the node says that one changed.
final myBotsProvider = AsyncNotifierProvider<MyBots, List<Bot>>(MyBots.new);

class MyBots extends AsyncNotifier<List<Bot>> {
  @override
  Future<List<Bot>> build() {
    ref.watch(accountIdProvider);
    final heard = ref
        .watch(liveProvider)
        .listen(const LiveInterest({'bots'}), (_) => ref.invalidateSelf(), unheard: const Duration(seconds: 30));
    ref.onDispose(heard.cancel);
    return ref.watch(buddyServiceProvider).fetchBots(limit: 200);
  }

  /// Reads them again; the ones that are known stay meanwhile.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {
      // Who shows them says it.
    }
  }

  /// Shows [bot] as it is now, before the node says so.
  void put(Bot bot) => state = AsyncData([for (final b in state.value ?? const <Bot>[]) b.id == bot.id ? bot : b]);
}
