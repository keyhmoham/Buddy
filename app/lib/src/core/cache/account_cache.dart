import 'dart:convert';

import 'package:sembast/sembast.dart';

/// How much one account's offline cache may hold. The cache is a convenience, never the source of truth,
/// so it is bounded: the oldest of everything goes first.
class CacheLimits {
  const CacheLimits({this.messagesPerChat = 400, this.chats = 150, this.docs = 800, this.docBytes = 16 * 1024 * 1024});

  /// Newest messages kept for one conversation; older ones are dropped (and fetched again if scrolled to).
  final int messagesPerChat;

  /// Conversations whose history is kept; the least recently used go first.
  final int chats;

  /// Cached answers of list/read actions (chat list, spaces, rooms, members, files, bots …).
  final int docs;

  /// Approximate size of those answers together.
  final int docBytes;
}

/// One message of a conversation as the node sent it, with the two fields the cache orders and finds it by.
class LogEntry {
  const LogEntry(this.id, this.ts, this.json);
  final String id;

  /// Milliseconds since the epoch: when the message was made.
  final int ts;

  /// The message exactly as the node sent it; the app's own models parse it again, so a cached message is
  /// never a different shape from a live one.
  final Map<String, dynamic> json;
}

/// What a conversation's cache can answer for a request.
class LogRead {
  const LogRead(this.entries, {required this.hasMore, required this.extra});

  /// Oldest first.
  final List<LogEntry> entries;

  /// Whether older messages than [entries] may exist (the cache has not seen the conversation's start).
  final bool hasMore;

  /// The non-message fields of the last answer (typing, blocked, tokens …).
  final Map<String, dynamic> extra;
}

/// One account's offline cache: a document database holding
///
///  * **docs**: the answer of a read action, by request (the chat list, a space's rooms, its files …);
///  * **logs**: a conversation's messages, one record per message, merged page by page and by live events,
///    with the knowledge of which end of the history is known.
///
/// One database exists per account (see `CacheBackend`); this class knows nothing of accounts beyond its
/// name, and never reads another's records.
class AccountCache {
  AccountCache(this.accountId, this._db, {this.limits = const CacheLimits()});

  final String accountId;
  final Database _db;
  final CacheLimits limits;

  static final _docs = StoreRef<String, Map<String, Object?>>('docs');
  static final _meta = StoreRef<String, Map<String, Object?>>('logs');
  static StoreRef<String, Map<String, Object?>> _log(String chat) =>
      StoreRef<String, Map<String, Object?>>('log:$chat');

  int _writes = 0;
  bool _closed = false;

  // ── docs ──────────────────────────────────────────────────────────────────

  Future<Object?> getDoc(String key) async {
    if (_closed) return null;
    final rec = await _docs.record(key).get(_db);
    return rec == null ? null : rec['j'];
  }

  /// [family] (`namespace.action`) lets a whole kind of answer be dropped together ([dropDocs]).
  Future<void> putDoc(String key, Object? json, {String family = ''}) async {
    if (_closed) return;
    final size = _approxBytes(json);
    // One answer larger than a fifth of the budget is not worth keeping.
    if (size > limits.docBytes ~/ 5) return;
    await _docs.record(key).put(_db, {'j': json, 'at': DateTime.now().millisecondsSinceEpoch, 'n': size, 'f': family});
    if (++_writes % 25 == 0) await _trimDocs();
  }

  /// Drops every doc of a family (`spaces.space_list` …) whose key starts with [prefix] (all, when empty).
  Future<void> dropDocs(String family, {String prefix = ''}) async {
    if (_closed) return;
    await _docs.delete(
      _db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('f', family),
          if (prefix.isNotEmpty) Filter.custom((r) => (r.key as String).startsWith(prefix)),
        ]),
      ),
    );
  }

  Future<void> _trimDocs() async {
    final all = await _docs.find(_db, finder: Finder(sortOrders: [SortOrder('at')]));
    var count = all.length;
    var bytes = all.fold<int>(0, (a, r) => a + ((r.value['n'] as int?) ?? 0));
    if (count <= limits.docs && bytes <= limits.docBytes) return;
    final keys = <String>[];
    for (final r in all) {
      // Down to three quarters, so trimming is not needed on every write.
      if (count <= limits.docs * 3 ~/ 4 && bytes <= limits.docBytes * 3 ~/ 4) break;
      keys.add(r.key);
      count--;
      bytes -= (r.value['n'] as int?) ?? 0;
    }
    await _docs.records(keys).delete(_db);
  }

  // ── logs ──────────────────────────────────────────────────────────────────

  /// Applies one page the node answered.
  ///
  /// [newest] pages are the conversation's current end; others are older pages ([anchor]: the time of
  /// the message the request paged back from). [hasMore]: the node says older messages exist.
  ///
  /// What stays correct: a message the node no longer sends inside the range this page covers is dropped
  /// (deleted/unsent elsewhere); a page that does not touch what is cached leaves a gap, so the old
  /// records are replaced by it rather than served as if contiguous.
  Future<void> applyPage(
    String chat,
    List<LogEntry> page, {
    required bool newest,
    required bool hasMore,
    int? anchor,
    Map<String, dynamic>? extra,
  }) async {
    if (_closed) return;
    final store = _log(chat);
    await _db.transaction((txn) async {
      final metaRec = _meta.record(chat);
      final meta = await metaRec.get(txn);
      var reachedStart = (meta?['start'] as bool?) ?? false;
      final held = await store.find(txn, finder: Finder(sortOrders: [SortOrder('t')]));
      final heldOldest = held.isEmpty ? null : held.first.value['t'] as int;
      final heldNewest = held.isEmpty ? null : held.last.value['t'] as int;
      final pageOldest = page.isEmpty ? null : page.map((e) => e.ts).reduce((a, b) => a < b ? a : b);

      var replace = false;
      if (newest) {
        if (held.isEmpty) {
          reachedStart = !hasMore;
        } else if (page.isEmpty) {
          // The conversation is empty now (or only hidden things remain).
          if (!hasMore) replace = true;
          reachedStart = !hasMore;
        } else if (!hasMore) {
          // The page is the whole conversation.
          replace = true;
          reachedStart = true;
        } else if (heldNewest! < pageOldest!) {
          // Nothing cached touches this page: older messages between them were not seen.
          replace = true;
          reachedStart = false;
        } else {
          // Overlap: whatever is cached inside the page's time range but missing from it was removed.
          final ids = {for (final e in page) e.id};
          final stale = [
            for (final r in held)
              if ((r.value['t'] as int) >= pageOldest && !ids.contains(r.key)) r.key,
          ];
          if (stale.isNotEmpty) await store.records(stale).delete(txn);
        }
      } else {
        // An older page: kept only when it continues what is held (it was asked for from inside it);
        // anything else would leave a gap that reads as history.
        if (held.isEmpty || anchor == null || anchor < heldOldest!) return;
        if (!hasMore) reachedStart = true;
      }
      if (replace) await store.drop(txn);
      for (final e in page) {
        await store.record(e.id).put(txn, {'t': e.ts, 'j': e.json});
      }
      var count = await store.count(txn);
      if (count > limits.messagesPerChat) {
        final extraRows = await store.findKeys(
          txn,
          finder: Finder(sortOrders: [SortOrder('t')], limit: count - limits.messagesPerChat),
        );
        await store.records(extraRows).delete(txn);
        count = limits.messagesPerChat;
        reachedStart = false;
      }
      final merged = <String, dynamic>{...?((meta?['x'] as Map?)?.cast<String, dynamic>()), ...?extra};
      await metaRec.put(txn, {
        'start': reachedStart,
        'at': DateTime.now().millisecondsSinceEpoch,
        'n': count,
        'x': merged,
      });
    });
    if (++_writes % 10 == 0) await _trimLogs();
  }

  /// A live message (or its edit) for a conversation the cache already holds. Ignored for one it does not
  /// know: a single message would make a one-message "history".
  Future<void> upsertLive(String chat, LogEntry e) async {
    if (_closed || !await _meta.record(chat).exists(_db)) return;
    final store = _log(chat);
    await _db.transaction((txn) async {
      await store.record(e.id).put(txn, {'t': e.ts, 'j': e.json});
      final meta = await _meta.record(chat).get(txn);
      if (meta != null) {
        final n = await store.count(txn);
        await _meta.record(chat).put(txn, {...meta, 'n': n});
      }
    });
  }

  Future<void> removeFromLog(String chat, String id) async {
    if (_closed) return;
    await _log(chat).record(id).delete(_db);
  }

  Future<void> dropLog(String chat) async {
    if (_closed) return;
    await _db.transaction((txn) async {
      await _log(chat).drop(txn);
      await _meta.record(chat).delete(txn);
    });
  }

  /// Conversations whose key starts with [prefix].
  Future<List<String>> logsWithPrefix(String prefix) async {
    if (_closed) return const [];
    return _meta.findKeys(_db, finder: Finder(filter: Filter.custom((r) => (r.key as String).startsWith(prefix))));
  }

  /// Removes a message from every conversation under [prefix] (a delete that names the message only).
  Future<void> removeMessageUnder(String prefix, String id) async {
    for (final chat in await logsWithPrefix(prefix)) {
      await removeFromLog(chat, id);
    }
  }

  Future<void> dropLogsUnder(String prefix) async {
    for (final chat in await logsWithPrefix(prefix)) {
      await dropLog(chat);
    }
  }

  /// What the cache can answer: the newest [limit] messages, or the [limit] before time [before].
  /// Null when it knows nothing for that request (so the caller reports the network failure instead of
  /// pretending the conversation is empty).
  Future<LogRead?> readLog(String chat, {int? before, required int limit}) async {
    if (_closed) return null;
    final meta = await _meta.record(chat).get(_db);
    if (meta == null) return null;
    final store = _log(chat);
    final rows = await store.find(
      _db,
      finder: Finder(
        filter: before == null ? null : Filter.lessThan('t', before),
        sortOrders: [SortOrder('t', false)],
        limit: limit,
      ),
    );
    final start = (meta['start'] as bool?) ?? false;
    if (rows.isEmpty && !(start && before == null)) {
      // Older than anything kept: only an empty conversation is known to have nothing.
      if (before != null && start) return LogRead(const [], hasMore: false, extra: _extra(meta));
      return null;
    }
    final asc = rows.reversed.toList();
    // Older ones exist when the start was never reached, or more are held than were asked for.
    final olderHeld = asc.isEmpty
        ? 0
        : await store.count(_db, filter: Filter.lessThan('t', asc.first.value['t'] as int));
    return LogRead(
      [for (final r in asc) LogEntry(r.key, r.value['t'] as int, (r.value['j'] as Map).cast<String, dynamic>())],
      hasMore: !start || olderHeld > 0,
      extra: _extra(meta),
    );
  }

  /// The kept messages of the conversations under [prefix] that [matches] accepts, newest first within each, the
  /// conversation read last first. At most [perChat] of one conversation, so a busy one does not hide the others.
  Future<List<(String, LogEntry)>> searchLogs(
    String prefix,
    bool Function(Map<String, dynamic> json) matches, {
    int limit = 20,
    int perChat = 3,
  }) async {
    final out = <(String, LogEntry)>[];
    if (_closed) return out;
    final chats = await _meta.findKeys(
      _db,
      finder: Finder(
        filter: Filter.custom((r) => (r.key as String).startsWith(prefix)),
        sortOrders: [SortOrder('at', false)],
      ),
    );
    for (final chat in chats) {
      if (_closed || out.length >= limit) break;
      final rows = await _log(chat).find(
        _db,
        finder: Finder(
          filter: Filter.custom((r) => matches((r['j'] as Map).cast<String, dynamic>())),
          sortOrders: [SortOrder('t', false)],
          limit: perChat,
        ),
      );
      for (final r in rows) {
        out.add((
          chat.substring(prefix.length),
          LogEntry(r.key, r.value['t'] as int, (r.value['j'] as Map).cast<String, dynamic>()),
        ));
      }
    }
    out.sort((a, b) => b.$2.ts.compareTo(a.$2.ts));
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  Map<String, dynamic> _extra(Map<String, Object?> meta) => ((meta['x'] as Map?) ?? const {}).cast<String, dynamic>();

  Future<void> _trimLogs() async {
    final all = await _meta.find(_db, finder: Finder(sortOrders: [SortOrder('at')]));
    final over = all.length - limits.chats;
    if (over <= 0) return;
    // A quarter of the cap extra, so this is not needed on every page.
    final drop = (over + limits.chats ~/ 4).clamp(0, all.length);
    for (final r in all.take(drop)) {
      await dropLog(r.key);
    }
  }

  // ── lifecycle ─────────────────────────────────────────────────────────────

  /// About how many bytes the records take.
  Future<int> size() async {
    if (_closed) return 0;
    var bytes = 0;
    for (final doc in await _docs.find(_db)) {
      bytes += doc.value['n'] as int? ?? 0;
    }
    for (final chat in await _meta.findKeys(_db)) {
      for (final message in await _log(chat).find(_db)) {
        bytes += _approxBytes(message.value);
      }
    }
    return bytes;
  }

  Future<void> clear() async {
    if (_closed) return;
    final chats = await _meta.findKeys(_db);
    for (final c in chats) {
      await _log(c).drop(_db);
    }
    await _meta.drop(_db);
    await _docs.drop(_db);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _db.close();
  }

  static int _approxBytes(Object? json) {
    try {
      return utf8.encode(jsonEncode(json)).length;
    } catch (_) {
      return 0;
    }
  }
}
