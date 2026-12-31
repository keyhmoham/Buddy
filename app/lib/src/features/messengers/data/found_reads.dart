import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/messenger_api.dart';
import '../../../domain/models/found_at.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_find.dart';

/// One tab's list of a found page, as far as it was read.
@immutable
class FoundTab {
  const FoundTab({this.hits = const [], this.next = '', this.error = '', this.loading = false, this.asked = false});
  final List<Found> hits;

  /// Where the list goes on; empty at its end.
  final String next;
  final String error;
  final bool loading;

  /// Whether its first answers are there.
  final bool asked;

  FoundTab copyWith({List<Found>? hits, String? next, String? error, bool? loading, bool? asked}) => FoundTab(
    hits: hits ?? this.hits,
    next: next ?? this.next,
    error: error ?? this.error,
    loading: loading ?? this.loading,
    asked: asked ?? this.asked,
  );
}

/// What a network showed of something so far.
@immutable
class FoundPageState {
  const FoundPageState({this.page, this.tab = '', this.error = '', this.tabs = const {}});

  factory FoundPageState.of(FoundPage page) => FoundPageState(
    page: page,
    tab: page.tab,
    tabs: {page.tab: FoundTab(hits: page.hits, next: page.next, asked: true)},
  );

  /// Null until it is read.
  final FoundPage? page;
  final String tab;

  /// Why the page itself is not there.
  final String error;
  final Map<String, FoundTab> tabs;

  FoundTab get list => tabs[tab] ?? const FoundTab();

  FoundPageState withTab(String name, FoundTab list) =>
      FoundPageState(page: page, tab: tab, error: error, tabs: {...tabs, name: list});
}

/// The page of something found: a person, a post with its answers, a feed.
final foundPageProvider = NotifierProvider.autoDispose
    .family<FoundPageReader, FoundPageState, ({MessengerFinder finder, FoundAt found})>(FoundPageReader.new);

class FoundPageReader extends Notifier<FoundPageState> {
  FoundPageReader(this.of);
  final ({MessengerFinder finder, FoundAt found}) of;

  Found get _hit => of.found.hit;

  Future<FoundPage> _ask(String target, {String tab = '', String cursor = '', bool hitsOnly = false}) => of.finder
      .foundPage(of.found.source.platform, of.found.source.login, target, tab: tab, cursor: cursor, hitsOnly: hitsOnly);

  @override
  FoundPageState build() {
    // Some answers carry their page.
    if (_hit.page case final here?) return FoundPageState.of(here);
    unawaited(_read());
    return const FoundPageState();
  }

  String _start = '';

  /// Opens on the tab [tab], once the page is read.
  void start(String tab) => _start = tab;

  Future<void> _read() async {
    try {
      final page = await _ask(_hit.id);
      if (!ref.mounted) return;
      state = FoundPageState.of(page);
      if (page.tabs.contains(_start)) show(_start);
    } on GatewayException catch (e) {
      if (ref.mounted) state = FoundPageState(page: state.page, tab: state.tab, tabs: state.tabs, error: e.message);
    }
  }

  /// Reads the page again, for a pull; what is there stays until then. The tabs are asked for again too.
  /// One that came with its answer cannot be asked for.
  Future<void> refresh() async => _hit.page == null ? await _read() : null;

  /// Reads again what could not be read: the page, or the rest of its list.
  Future<void> retry() {
    if (state.error.isEmpty) return more();
    if (state.page == null) state = const FoundPageState();
    return _read();
  }

  /// The first answers of the tab, or the next ones.
  Future<void> more() async {
    final tab = state.tab, before = state.list;
    if (before.loading) return;
    state = state.withTab(tab, before.copyWith(loading: true, error: ''));
    try {
      final page = await _ask(state.page?.about?.id ?? _hit.id, tab: tab, cursor: before.next, hitsOnly: true);
      if (!ref.mounted) return;
      final now = state.tabs[tab]!;
      state = state.withTab(
        tab,
        // A network that names the same place again has nothing more.
        FoundTab(hits: [...now.hits, ...page.hits], next: page.next == before.next ? '' : page.next, asked: true),
      );
    } on GatewayException catch (e) {
      if (ref.mounted) state = state.withTab(tab, state.tabs[tab]!.copyWith(loading: false, error: e.message));
    }
  }

  void show(String tab) {
    _start = tab;
    if (tab == state.tab) return;
    state = FoundPageState(page: state.page, tab: tab, error: state.error, tabs: state.tabs);
    if (!state.list.asked) unawaited(more());
  }

  /// An answer the person wrote takes its place under what it answers.
  void replied(Found to, Found mine) {
    final list = state.list, hits = list.hits;
    final at = hits.indexWhere((h) => h.id == to.id);
    if (to.id == (state.page?.about ?? _hit).id) {
      state = state.withTab(state.tab, list.copyWith(hits: [mine, ...hits]));
    } else if (at >= 0) {
      state = state.withTab(
        state.tab,
        list.copyWith(hits: [...hits.take(at + 1), mine.under(hits[at].depth + 1), ...hits.skip(at + 1)]),
      );
    }
  }
}
