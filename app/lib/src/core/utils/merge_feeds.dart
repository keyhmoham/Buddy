/// Several lists that are each read page by page, put into one.
///
/// No list's own order is touched: a network may rank its posts instead of dating them. The next item is the newest
/// of the lists' next ones ([when]), or without it the lists take turns. The result ends where a list that goes on is
/// used up, so that its next page never lands above something already on screen; [MergedFeed.wanted] says which lists those are.
library;

/// One of the lists: what was read of it, and whether there is more to read.
typedef FeedPart<T> = ({List<T> items, bool more});

typedef MergedFeed<T> = ({List<T> items, Set<int> wanted});

MergedFeed<T> mergeFeeds<T>(List<FeedPart<T>> parts, {DateTime Function(T item)? when}) {
  final at = List.filled(parts.length, 0);
  final out = <T>[];
  while (true) {
    final wanted = {
      for (final (i, p) in parts.indexed)
        if (at[i] >= p.items.length && p.more) i,
    };
    if (wanted.isNotEmpty) return (items: out, wanted: wanted);
    int? next;
    for (final (i, p) in parts.indexed) {
      if (at[i] >= p.items.length) continue;
      final before = next == null
          ? true
          : when == null
          ? at[i] < at[next]
          : when(p.items[at[i]]).isAfter(when(parts[next].items[at[next]]));
      if (before) next = i;
    }
    if (next == null) return (items: out, wanted: const {});
    out.add(parts[next].items[at[next]++]);
  }
}
