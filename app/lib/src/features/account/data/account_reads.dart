import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/bale_pay.dart';
import '../../../domain/models/bot.dart';
import '../domain/account_area.dart';

/// The person's credits.
final walletProvider = FutureProvider.autoDispose<Wallet>((ref) {
  ref.follow({'wallet'});
  return ref.watch(tootiServiceProvider).fetchWallet();
});

/// What the node answers for each call of an account area, by the call's
/// label. One that fails is {'error': why}: the others still show.
final accountAreaProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, AccountArea>((ref, area) async {
  if (area.follows.isNotEmpty) ref.follow(area.follows);
  final service = ref.watch(tootiServiceProvider);
  Future<MapEntry<String, dynamic>> read(AccountCall call) async {
    try {
      return MapEntry(
        call.label,
        await service.invokeAction(call.namespace, call.action, body: call.body, timeout: const Duration(minutes: 3)),
      );
    } catch (error) {
      return MapEntry(call.label, {'error': '$error'});
    }
  }

  return Map.fromEntries(await Future.wait(area.loads.map(read)));
});

/// What this server sells through Bale; off where it sells nothing, has no
/// gateway or does not answer.
final balePayInfoProvider = FutureProvider.autoDispose<BalePayInfo>((ref) async {
  final api = ref.watch(balePayProvider);
  if (api == null) return BalePayInfo.off;
  return api.balePayInfo().catchError((_) => BalePayInfo.off);
});
