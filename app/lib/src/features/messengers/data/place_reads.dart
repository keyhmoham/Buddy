import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/merge_feeds.dart';
import '../../../data/repositories/messengers.dart';
import '../../../data/services/messenger_api.dart';
import '../../../domain/models/found_at.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_find.dart';

/// The person's accounts whose network has a place to read ([Places]): a feed, stories, reels. A network joins a page of
/// Tooti by naming the place, and nothing on the page asks which network it is.
final placeSourcesProvider = NotifierProvider.autoDispose.family<PlaceSources, List<FindSource>, String>(
  PlaceSources.new,
);

class PlaceSources extends Notifier<List<FindSource>> {
  PlaceSources(this.place);
  final String place;

  @override
  List<FindSource> build() {
    final repo = ref.watch(messengersProvider);
    if (repo == null || repo.api is! MessengerFinder) return const [];
    List<FindSource> now() => [
      for (final p in repo.platforms)
        if (p.places.contains(place))
          for (final l in p.logins)
            if (l.state != 'BAD_CREDENTIALS')
              FindSource(
                platform: p.id,
                name: p.logins.length > 1 && l.name.isNotEmpty ? l.name : p.name,
                login: l.id,
                offers: p.finds,
              ),
    ];
    void look() {
      final next = now();
      if (!listEquals([for (final s in next) s.key], [for (final s in state) s.key])) state = next;
    }

    repo.addListener(look);
    ref.onDispose(() => repo.removeListener(look));
    return now();
  }
}

/// What was read of a place from one account.
@immutable
class PlaceList {
  const PlaceList(
    this.source, {
    this.hits = const [],
    this.next = '',
    this.error = '',
    this.loading = false,
    this.asked = false,
  });
  final FindSource source;
  final List<Found> hits;
  final String next;

  /// Why the last read failed; what was there before stays.
  final String error;
  final bool loading;

  /// Whether its first answers are there.
  final bool asked;

  /// Whether it has more, and may be asked for it without the person saying so.
  bool get more => next.isNotEmpty && error.isEmpty;

  PlaceList copyWith({List<Found>? hits, String? next, String? error, bool? loading, bool? asked}) => PlaceList(
    source,
    hits: hits ?? this.hits,
    next: next ?? this.next,
    error: error ?? this.error,
    loading: loading ?? this.loading,
    asked: asked ?? this.asked,
  );

  FeedPart<FoundAt> get part => (items: [for (final h in hits) FoundAt(source, h)], more: more);
}

/// A place as far as it was read, account by account.
@immutable
class PlaceState {
  const PlaceState([this.lists = const []]);
  final List<PlaceList> lists;

  /// The accounts taking turns, each in its own order.
  List<FoundAt> get items => mergeFeeds([for (final l in lists) l.part]).items;

  /// Nothing to show yet, and an answer is on its way.
  bool get waiting => lists.any((l) => l.loading || !l.asked && l.error.isEmpty) && lists.every((l) => l.hits.isEmpty);
  bool get loading => lists.any((l) => l.loading);
  List<PlaceList> get failed => [
    for (final l in lists)
      if (l.error.isNotEmpty) l,
  ];
}

/// Reads a place of every account that has it. Nothing is asked before a page that shows it says so ([ask]).
final placeProvider = NotifierProvider.autoDispose.family<PlaceReader, PlaceState, String>(PlaceReader.new);

class PlaceReader extends Notifier<PlaceState> {
  PlaceReader(this.place);
  final String place;
  bool _wanted = false;
  DateTime? _at;

  @override
  PlaceState build() {
    final had = {for (final l in stateOrNull?.lists ?? const <PlaceList>[]) l.source.key: l};
    final sources = ref.watch(placeSourcesProvider(place));
    if (_wanted) unawaited(Future.microtask(ask));
    return PlaceState([for (final s in sources) had[s.key] ?? PlaceList(s)]);
  }

  /// Reads the first page of the accounts that were not asked yet.
  Future<void> ask() async {
    if (!ref.mounted) return;
    _wanted = true;
    await _each((l) => !l.asked && l.error.isEmpty);
  }

  /// Reads the first pages again; what is on screen stays until they are here.
  Future<void> refresh() => _each((_) => true, again: true);

  /// The same when the last look is older than [age].
  Future<void> freshen(Duration age) async {
    if (_at case final at? when DateTime.now().difference(at) > age) await refresh();
  }

  /// Reads on in the accounts [mergeFeeds] ran out of, all of them when [only] says nothing.
  Future<void> more([Set<String>? only]) =>
      _each((l) => l.asked && l.more && (only == null || only.contains(l.source.key)));

  /// Asks the accounts again that did not answer.
  Future<void> retry() => _each((l) => l.error.isNotEmpty);

  Future<void> _each(bool Function(PlaceList) which, {bool again = false}) => Future.wait([
    for (final l in state.lists)
      if (!l.loading && which(l)) _read(l, from: again ? '' : l.next),
  ]);

  Future<void> _read(PlaceList l, {required String from}) async {
    final finder = ref.read(messengersProvider)?.api;
    if (finder is! MessengerFinder) return;
    final first = from.isEmpty;
    if (first) _at = DateTime.now();
    _set(l.source, (l) => l.copyWith(loading: true, error: ''));
    try {
      final page = await (finder as MessengerFinder).foundPage(
        l.source.platform,
        l.source.login,
        Places.target(place),
        cursor: from,
        hitsOnly: !first,
      );
      _set(l.source, (l) {
        final before = first ? const <Found>[] : l.hits;
        final known = {for (final h in before) h.id};
        final hits = [
          ...before,
          for (final h in page.hits)
            if (known.add(h.id)) h,
        ];
        // A page that brings nothing new ends the list, or it would be asked for forever.
        final on = hits.length > before.length && page.next != from;
        return PlaceList(l.source, hits: hits, next: on ? page.next : '', asked: true);
      });
    } on GatewayException catch (e) {
      _set(l.source, (l) => l.copyWith(loading: false, error: e.message));
    }
  }

  void _set(FindSource s, PlaceList Function(PlaceList) change) {
    if (!ref.mounted) return;
    state = PlaceState([for (final l in state.lists) l.source.key == s.key ? change(l) : l]);
  }
}
