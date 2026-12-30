import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/repositories/messengers.dart';
import '../../../../data/services/messenger_api.dart';
import 'found_actions.dart';
import 'found_page.dart';
import 'network_search.dart';

/// What can be done with the posts, reels and stories of a place. One for all of them, so that a post liked in one shows it in
/// the others. Null without messengers.
final placeActionsProvider = Provider.autoDispose<FoundActions?>((ref) {
  final repo = ref.watch(messengersProvider), api = repo?.api;
  if (repo == null || api is! MessengerFinder) return null;
  final search = NetworkSearch(repo, api as MessengerFinder);
  ref.onDispose(search.dispose);
  return foundActions(search);
});
