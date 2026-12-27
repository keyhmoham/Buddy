import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/bot.dart';

/// Whom an account follows, or who follows it.
final followsProvider = FutureProvider.autoDispose
    .family<List<AccountSummary>, ({String account, bool following})>((ref, of) {
      final service = ref.watch(buddyServiceProvider);
      return of.following ? service.fetchFollowing(accountId: of.account) : service.fetchFollowers(accountId: of.account);
    });
