import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/live/live_event.dart';
import '../../../data/providers.dart';
import '../../../domain/models/room_message.dart';

/// The questions people and agents asked the person and wait on.
final requestsProvider = AsyncNotifierProvider.autoDispose<Requests, List<Packet>>(Requests.new);

class Requests extends AsyncNotifier<List<Packet>> {
  @override
  Future<List<Packet>> build() {
    ref.watch(accountIdProvider);
    final heard = ref
        .watch(liveProvider)
        .listen(const LiveInterest({'requests'}), (_) => ref.invalidateSelf(), unheard: const Duration(seconds: 15));
    ref.onDispose(heard.cancel);
    return ref.watch(buddyServiceProvider).fetchPendingRequests();
  }

  Future<void> answer(Packet request, String body) async {
    await ref.read(buddyServiceProvider).respondToAsk(request.id, body);
    ref.invalidateSelf();
  }
}
