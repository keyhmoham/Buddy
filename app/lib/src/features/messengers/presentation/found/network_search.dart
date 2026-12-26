import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../data/repositories/messenger_repository.dart';
import 'found_deeds.dart';
import '../../../../domain/models/gateway_exception.dart';

/// One place a search can go: an account of the person on a network, or a network that answers without one.
class FindSource {
  const FindSource({required this.platform, required this.name, required this.offers, this.login = ''});
  final String platform;

  /// The account's id; empty when the network is searched without an account.
  final String login;

  /// The account's own name where the person has several on the network, else the network's.
  final String name;
  final List<FindOffer> offers;

  String get key => '$platform|$login';

  /// Whether everything it offers has to be turned on by hand.
  bool get onlyRisky => offers.every((o) => o.risky);
}

enum FindState { idle, loading, done, failed }

/// One question to one source: a kind of thing, and what came back.
class FindSlot {
  FindSlot(this.source, this.offer, this.query);
  final FindSource source;
  final FindOffer offer;
  final String query;

  FindState state = FindState.idle;
  List<Found> hits = const [];
  String next = '';
  FindQuota? quota;
  String error = '';
  bool loadingMore = false;

  /// The network asked to wait until then (ms).
  int waitUntil = 0;

  /// Whether the search itself was made: one with an allowance is only priced at first.
  bool asked = false;
}

/// An answer and where it came from.
class FoundAt {
  const FoundAt(this.source, this.hit);
  final FindSource source;
  final Found hit;
}

/// Searches the person's messengers for Explore.
///
/// A question goes to a network only when the person presses search (or opens a kind that shows what is popular), never
/// while they type. Each network answers on its own: a slow or failing one holds up nobody. Nothing is kept: answers live
/// until the words change. What the person chose (which networks to ask) is remembered on the device.
class NetworkSearch extends ChangeNotifier {
  NetworkSearch(this.repo, this.finder, {this.choices}) {
    repo.addListener(_repoChanged);
    choices?.addListener(_repoChanged);
    if (choices == null) unawaited(restored = _restore());
  }

  /// The search whose choice of networks this one follows, instead of its own.
  final NetworkSearch? choices;

  /// Done once what the person chose before has been read.
  Future<void> restored = Future.value();

  final MessengerRepository repo;
  final MessengerFinder finder;

  /// What the person did to posts and people since they were read.
  late final deeds = FoundDeeds(finder);

  static const prefsKey = 'buddy.find.sources';

  /// Networks asked without a first tap on their badge. The others are left to the person: they are meant to be used from
  /// their own apps, and see every search as account activity.
  static const _onAtFirst = {'telegram', 'bluesky', 'discord', 'slack', 'zulip', 'irc', 'signal', 'gvoice', 'gmessages', 'whatsapp'};

  /// How many questions one network is asked at the same time.
  static const _perSource = 2;

  final Map<String, FindSlot> _slots = {};
  final Map<String, bool> _on = {};
  final Set<String> _careful = {};
  final Map<String, int> _running = {};
  final List<(FindSlot, Future<void> Function())> _waiting = [];
  final Set<String> _seenAds = {};
  int _generation = 0;
  bool _disposed = false;

  String _query = '';
  Set<String> _kinds = const {};

  /// The words last sent to the networks; null before any were.
  String? submitted;

  /// What a media search is narrowed to, and the order of a post search.
  String media = 'photo';
  String sort = '';

  /// The messages of this device that match (see [MessengerFinder.searchKept]).
  List<KeptMessage> kept = const [];
  Timer? _keptWait;

  String _sources = '';
  void _repoChanged() {
    final now = sources.map((s) => '${s.key}:${s.offers.length}${choices == null ? '' : ':${isOn(s)}'}').join(',');
    if (now == _sources) return;
    _sources = now;
    // A network that came or was turned on since: what is asked already is not asked again.
    if (submitted == '') _ask();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _keptWait?.cancel();
    repo.removeListener(_repoChanged);
    choices?.removeListener(_repoChanged);
    deeds.dispose();
    super.dispose();
  }

  // ── where to search ─────────────────────────────────────────────────────

  List<FindSource> get sources => [
        for (final p in repo.platforms)
          if (p.finds.isNotEmpty) ...[
            for (final l in p.logins)
              if (l.state != 'BAD_CREDENTIALS') FindSource(platform: p.id, name: p.logins.length > 1 && l.name.isNotEmpty ? l.name : p.name, login: l.id, offers: p.finds),
            if (p.logins.isEmpty && p.finds.any((f) => f.public)) FindSource(platform: p.id, name: p.name, offers: [for (final f in p.finds) if (f.public) f]),
          ],
      ];

  bool offers(Set<String> kinds) => sources.any((s) => s.offers.any((o) => kinds.contains(o.kind)));

  List<FindSource> sourcesOf(Set<String> kinds) => [for (final s in sources) if (s.offers.any((o) => kinds.contains(o.kind))) s];

  static bool _byDefault(FindSource s) => _onAtFirst.contains(s.platform) && !s.onlyRisky;

  bool isOn(FindSource s) => choices?.isOn(s) ?? _on[s.key] ?? _byDefault(s);

  /// Whether the person changed which networks are asked.
  bool get chosen => sources.any((s) => isOn(s) != _byDefault(s) || isCareful(s));

  /// Whether the person agreed to searches this network may hold against the account.
  bool isCareful(FindSource s) => choices?.isCareful(s) ?? _careful.contains(s.key);

  void setOn(FindSource s, bool on) {
    _on[s.key] = on;
    unawaited(_save());
    if (on) _ask();
    _notify();
  }

  void setCareful(FindSource s, bool on) {
    on ? _careful.add(s.key) : _careful.remove(s.key);
    if (on) _on[s.key] = true;
    unawaited(_save());
    if (on) _ask();
    _notify();
  }

  bool _allowed(FindSource s, FindOffer o) => isOn(s) && (!o.risky || isCareful(s));

  Future<void> _restore() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map;
      for (final e in (j['on'] as Map).entries) {
        _on.putIfAbsent('${e.key}', () => e.value == true);
      }
      _careful.addAll([for (final k in j['careful'] as List) '$k']);
      _notify();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode({'on': _on, 'careful': _careful.toList()}));
    } catch (_) {}
  }

  // ── asking ──────────────────────────────────────────────────────────────

  /// What the page is searched for now: the words typed and the kinds on screen. New words drop the answers to the old
  /// ones and are looked for among this device's own messages; words already sent are asked of new kinds too. With no
  /// words, a kind that has something popular or recommended shows it.
  void look(String q, Set<String> kinds) {
    q = q.trim();
    final reworded = q != _query;
    if (!reworded && setEquals(kinds, _kinds)) return;
    _query = q;
    _kinds = kinds;
    if (reworded) {
      _forget();
      submitted = null;
      _keptWait?.cancel();
      if (q.length < 2) {
        kept = const [];
      } else {
        _keptWait = Timer(const Duration(milliseconds: 320), () => unawaited(_searchKept(q)));
      }
    }
    if (q.isEmpty) submitted = kinds.isEmpty ? null : '';
    _ask();
    _notify();
  }

  Future<void> _searchKept(String q) async {
    final found = await finder.searchKept(q, limit: 30).catchError((Object _) => const <KeptMessage>[]);
    if (_disposed || q != _query) return;
    kept = [for (final k in found) if (repo.chat(k.chatId) != null) k];
    _notify();
  }

  /// Sends the words to the networks that are on.
  void submit() {
    if (_query.isEmpty || _kinds.isEmpty) return;
    submitted = _query;
    _ask();
    _notify();
  }

  void setMedia(String m) {
    if (m == media) return;
    media = m;
    _ask();
    _notify();
  }

  void setSort(String s) {
    if (s == sort) return;
    sort = s;
    _ask();
    _notify();
  }

  void clear() {
    _query = '';
    _kinds = const {};
    submitted = null;
    kept = const [];
    _keptWait?.cancel();
    _forget();
    _notify();
  }

  void _forget() {
    _generation++;
    _slots.clear();
    _waiting.clear();
    _running.clear();
  }

  /// Whether [o] is asked as things are now. In a search of everything, media stays in its own tab.
  bool _wanted(FindOffer o) {
    if (!_kinds.contains(o.kind)) return false;
    if (submitted == '' && !o.discover) return false;
    if (o.kind == FindKinds.media && !o.media.contains(media)) return false;
    return true;
  }

  String _keyOf(FindSource s, FindOffer o) => [s.key, o.kind, if (o.kind == FindKinds.media) media, if (o.sorts.contains(sort)) sort].join('|');

  void _ask() {
    final q = submitted;
    if (q == null) return;
    for (final s in sources) {
      for (final o in s.offers) {
        if (!_wanted(o) || !_allowed(s, o)) continue;
        final key = _keyOf(s, o);
        if (_slots.containsKey(key)) continue;
        final slot = _slots[key] = FindSlot(s, o, q);
        _run(slot, check: o.quota);
      }
    }
  }

  /// The slots on screen now, a network after another.
  List<FindSlot> slotsOf(Set<String> kinds) => [
        for (final s in sources)
          for (final o in s.offers)
            if (kinds.contains(o.kind) && _wanted(o) && _allowed(s, o))
              if (_slots[_keyOf(s, o)] case final FindSlot slot) slot,
      ];

  void _run(FindSlot slot, {bool check = false, int stars = 0, bool more = false}) {
    if (more) {
      slot.loadingMore = true;
    } else {
      slot.state = FindState.loading;
    }
    slot.error = '';
    slot.waitUntil = 0;
    final generation = _generation;
    final m = slot.offer.kind == FindKinds.media ? media : '';
    final so = slot.offer.sorts.contains(sort) ? sort : '';
    _queue(slot, () async {
      try {
        final page = await finder.find(slot.source.platform, slot.source.login, slot.offer.kind, slot.query, cursor: more ? slot.next : '', limit: 20, media: m, sort: so, check: check, payStars: stars);
        if (generation != _generation) return;
        if (page.waitUntil > 0) {
          slot.waitUntil = page.waitUntil;
          slot.state = more ? FindState.done : FindState.failed;
        } else {
          final seen = {for (final h in slot.hits) _idOf(h)};
          slot.hits = [if (more) ...slot.hits, for (final h in page.hits) if (!more || seen.add(_idOf(h))) h];
          slot.next = page.next;
          slot.quota = page.quota ?? slot.quota;
          slot.state = FindState.done;
          // An allowance that is used up answers with its price instead of results.
          final priced = page.quota != null && page.hits.isEmpty && !page.quota!.free && page.quota!.left <= 0 && stars == 0;
          slot.asked = !check && !priced && !(page.quota?.premium ?? false);
          // Nothing to spend: no reason to ask first.
          if (check && (page.quota == null || page.quota!.free)) _run(slot);
        }
      } on GatewayException catch (e) {
        if (generation != _generation) return;
        slot.error = e.message;
        slot.state = more ? FindState.done : FindState.failed;
      } catch (_) {
        if (generation != _generation) return;
        slot.error = ' ';
        slot.state = more ? FindState.done : FindState.failed;
      } finally {
        if (more) slot.loadingMore = false;
      }
    });
    _notify();
  }

  static String _idOf(Found h) => '${h.kind}:${h.id}:${h.message?.id ?? ''}';

  /// One network is asked a few things at a time, not everything at once.
  void _queue(FindSlot slot, Future<void> Function() job) {
    _waiting.add((slot, job));
    _pump();
  }

  void _pump() {
    for (final w in [..._waiting]) {
      final key = w.$1.source.key;
      if ((_running[key] ?? 0) >= _perSource) continue;
      _waiting.remove(w);
      _running[key] = (_running[key] ?? 0) + 1;
      final generation = _generation;
      unawaited(w.$2().whenComplete(() {
        if (generation != _generation || _disposed) return;
        _running[key] = (_running[key] ?? 1) - 1;
        _notify();
        _pump();
      }));
    }
  }

  void retry(FindSlot slot) => _run(slot, check: slot.offer.quota && !slot.asked);

  void more(FindSlot slot) {
    if (slot.next.isEmpty || slot.loadingMore) return;
    _run(slot, more: true);
  }

  /// Runs a search that uses up an allowance, or that the person agreed to pay [stars] for.
  void spend(FindSlot slot, {int stars = 0}) => _run(slot, stars: stars);

  // ── what came back ──────────────────────────────────────────────────────

  /// The answers of [kinds], the networks taking turns, so no network's ranking buries another's.
  List<FoundAt> hitsOf(Set<String> kinds) {
    final lists = [for (final s in slotsOf(kinds)) if (s.hits.isNotEmpty) s];
    final out = <FoundAt>[];
    final seen = <String>{};
    for (var i = 0; ; i++) {
      var any = false;
      for (final s in lists) {
        if (i >= s.hits.length) continue;
        any = true;
        final h = s.hits[i];
        if (seen.add('${s.source.key}:${_idOf(h)}')) out.add(FoundAt(s.source, h));
      }
      if (!any) return out;
    }
  }

  /// Whether an answer of one of [kinds] came back, on screen or not.
  bool anyOf(Set<String> kinds) => _slots.values.any((s) => kinds.contains(s.offer.kind) && s.hits.isNotEmpty);

  /// How a source stands now: loading, failed, done or idle (not asked).
  FindState stateOf(FindSource s) {
    final mine = [for (final slot in slotsOf(_kinds)) if (slot.source.key == s.key) slot];
    if (mine.isEmpty) return FindState.idle;
    if (mine.any((x) => x.state == FindState.loading)) return FindState.loading;
    if (mine.every((x) => x.state == FindState.failed)) return FindState.failed;
    return FindState.done;
  }

  bool get busy => slotsOf(_kinds).any((s) => s.state == FindState.loading);

  Set<String> get kinds => _kinds;

  bool get hasQuery => _query.isNotEmpty;

  /// Tells the network that an answer it was paid to show was seen, once.
  void adSeen(FoundAt f) {
    if (f.hit.sponsored && _seenAds.add(f.hit.ad)) unawaited(_report(f, 'view'));
  }

  void adTapped(FoundAt f) {
    if (f.hit.sponsored) unawaited(_report(f, 'click'));
  }

  Future<void> _report(FoundAt f, String event) async {
    try {
      await finder.sponsorEvent(f.source.platform, f.source.login, f.hit.ad, event);
    } catch (_) {}
  }
}
