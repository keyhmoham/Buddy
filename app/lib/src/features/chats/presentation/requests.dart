import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/room_message.dart';

/// The questions people and agents asked the person and wait on.
final requestsProvider = AsyncNotifierProvider.autoDispose<Requests, List<Packet>>(Requests.new);

class Requests extends AsyncNotifier<List<Packet>> {
  @override
  Future<List<Packet>> build() {
    ref
      ..watch(accountIdProvider)
      ..follow(const {'requests'}, unheard: const Duration(seconds: 15));
    return ref.watch(tootiServiceProvider).fetchPendingRequests();
  }

  Future<void> answer(Packet request, String body) async {
    await ref.read(tootiServiceProvider).respondToAsk(request.id, body);
    if (ref.mounted) ref.invalidateSelf();
  }
}
