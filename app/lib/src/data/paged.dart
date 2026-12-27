import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A list that is read a page at a time.
@immutable
class Paged<T> {
  const Paged(this.items, {this.hasMore = false, this.loadingMore = false, this.moreError});

  final List<T> items;
  final bool hasMore;
  final bool loadingMore;

  /// Why the next page is not there.
  final Object? moreError;

  Paged<T> withItems(List<T> items) => Paged(items, hasMore: hasMore, loadingMore: loadingMore, moreError: moreError);
}

/// Reads such a list: the first page when it is watched, the next on [more].
abstract class PagedNotifier<T> extends AsyncNotifier<Paged<T>> {
  /// Reads what comes after [before]; the first page when that is empty.
  Future<({List<T> items, bool more})> read(List<T> before);

  /// What makes two items the same: a page that repeats one adds it once.
  Object idOf(T item) => item as Object;

  /// The first page, or, when the list is read again, as much of it as was
  /// there: whoever scrolled down stays where they are.
  @override
  Future<Paged<T>> build() async {
    final had = state.value?.items.length ?? 0;
    var list = _after(const [], await read(const []));
    while (list.hasMore && list.items.length < had && ref.mounted) {
      list = _after(list.items, await read(list.items));
    }
    return list;
  }

  Paged<T> _after(List<T> before, ({List<T> items, bool more}) page) {
    final known = {for (final item in before) idOf(item)};
    final fresh = [
      for (final item in page.items)
        if (known.add(idOf(item))) item,
    ];
    // Nothing new ends the list, so that a node which ignores where to start
    // can never make it repeat itself forever.
    return Paged([...before, ...fresh], hasMore: page.more && fresh.isNotEmpty);
  }

  Future<void> more() async {
    final now = state.value;
    if (now == null || state.isLoading || now.loadingMore || !now.hasMore) return;
    state = AsyncData(Paged(now.items, hasMore: true, loadingMore: true));
    try {
      final page = await read(now.items);
      // Read again meanwhile: this page belongs to the list before that.
      if (ref.mounted) state = AsyncData(_after(now.items, page));
    } catch (e) {
      if (ref.mounted) state = AsyncData(Paged(now.items, hasMore: true, moreError: e));
    }
  }
}
