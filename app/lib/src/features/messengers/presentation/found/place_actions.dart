import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/repositories/messengers.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/found_at.dart';
import 'found_actions.dart';
import 'network_search.dart';

/// What can be done with the posts, reels and stories of a place. One for all of them, so that a post liked in one shows it in
/// the others. Null without messengers.
final placeActionsProvider = Provider.autoDispose<FoundActions?>((ref) {
  final repo = ref.watch(messengersProvider), api = repo?.api;
  if (repo == null || api is! MessengerFinder) return null;
  final search = NetworkSearch(repo, api as MessengerFinder);
  ref.onDispose(search.dispose);
  return FoundActions(search);
});

/// Where to ask for what [network] shows, for a page that was opened by its
/// address: the account [login] of the person, else any of theirs there, else
/// the network without one. Null when it shows nothing without an account.
final findSourceProvider = FutureProvider.autoDispose.family<FindSource?, ({String network, String login})>((
  ref,
  of,
) async {
  final search = ref.watch(placeActionsProvider)?.search;
  if (search == null) return null;
  final repo = search.repo;
  if (repo.platforms.isEmpty && repo.available != true) await repo.init();
  if (repo.platforms.isEmpty) await repo.refreshPlatforms();
  final all = search.sources.where((s) => s.platform == of.network);
  return all.where((s) => s.login == of.login).firstOrNull ?? all.firstOrNull;
});

/// The short video [id] of [network] that an address names; null when it can
/// not be read any more.
final linkedReelProvider = FutureProvider.autoDispose.family<FoundAt?, ({String network, String login, String id})>((
  ref,
  of,
) async {
  final source = await ref.watch(findSourceProvider((network: of.network, login: of.login)).future);
  final search = ref.watch(placeActionsProvider)?.search;
  if (source == null || search == null) return null;
  try {
    final about = (await search.finder.foundPage(source.platform, source.login, of.id)).about;
    return about == null ? null : FoundAt(source, about);
  } catch (_) {
    return null;
  }
});
