import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/paged.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../data/repositories/my_places.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/mcp_directory.dart';

typedef CatalogApp = ({String id, String name, String auth, String avatar});

/// The apps of this node, and the person's own, that a space does not have.
final appCatalogProvider = FutureProvider.autoDispose.family<List<CatalogApp>, String>((ref, space) async {
  final (catalog, here, mine) = await (
    ref.watch(tootiServiceProvider).mcpCatalog(),
    ref.watch(spaceBotsProvider(space).future),
    // The catalog stands without the person's own apps.
    ref.watch(myBotsProvider.future).catchError((_) => const <Bot>[]),
  ).wait;
  final skip = {for (final b in here) b.id};
  final listed = {for (final t in catalog) t.id};
  return [
    for (final t in catalog)
      if (!skip.contains(t.id)) t,
    for (final b in mine)
      if (b.isTool && !b.isSandbox && !skip.contains(b.id) && !listed.contains(b.id))
        (id: b.id, name: b.name, auth: '', avatar: b.avatar),
  ];
});

/// Which servers of the directory a space already has, by their key.
final installedServersProvider = FutureProvider.autoDispose.family<Set<String>, String>((ref, space) async {
  final here = await ref.watch(spaceBotsProvider(space).future);
  return ref.watch(tootiServiceProvider).directoryKeysIn(space, {for (final b in here) b.id});
});

/// How the directory sorts servers by sign-in, to filter by; null when this
/// node has no directory.
final directoryFiltersProvider = FutureProvider.autoDispose<List<GlamaFilter>?>((ref) async {
  final service = ref.watch(tootiServiceProvider);
  if (!await service.glamaEnabled()) return null;
  // Filters are an extra: the search stands alone.
  return service.glamaAttributes().catchError((_) => const <GlamaFilter>[]);
});

/// Words to look for in the directory, and a filter of it ('all' for none).
typedef DirectoryAsk = ({String words, String filter});

final directoryProvider = AsyncNotifierProvider.autoDispose.family<Directory, Paged<GlamaPage>, DirectoryAsk>(
  Directory.new,
);

class Directory extends PagedNotifier<GlamaPage> {
  Directory(this.ask);
  final DirectoryAsk ask;

  @override
  Future<({List<GlamaPage> items, bool more})> read(List<GlamaPage> before) async {
    final page = await ref
        .read(tootiServiceProvider)
        .glamaSearch(
          query: ask.words,
          attributes: [if (ask.filter != 'all') 'auth:${ask.filter}'],
          after: before.lastOrNull?.next ?? '',
        );
    return (items: [page], more: page.hasMore);
  }
}

/// One server of the directory, with its tools.
final directoryServerProvider = FutureProvider.autoDispose.family<GlamaConnector, String>(
  (ref, key) => ref.watch(tootiServiceProvider).glamaGet(key),
);
