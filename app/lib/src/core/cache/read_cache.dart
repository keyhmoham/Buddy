import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'account_cache.dart';
import 'account_files.dart';
import 'account_scope.dart';
import 'cache_backend.dart';
import 'cache_policy.dart';

/// The app's offline cache, as the API client uses it.
///
/// **One cache, at the one place every request passes** (`BuddyApiClient.call`), so every screen gets it
/// without being rewritten and no screen can forget it:
///
///  * a successful read named by [CachePolicy] is stored (a conversation's messages are merged into its
///    log, other answers are kept whole);
///  * when the node cannot be reached, the same read is answered from the cache;
///  * [recall] gives a screen the cached answer at once, before the network answers (stale-while-revalidate).
///
/// **Per account, and only for the account that is signed in.** [bind] is called with the session's account
/// whenever it changes; the previous account's database is closed and removed the moment another account is
/// bound, and [wipe] removes it on sign-out. A response that arrives after its account stopped being the
/// bound one is dropped, never written.
class ReadCache {
  ReadCache(this.backend, {this.policy = const CachePolicy()});

  final CacheBackend backend;
  final CachePolicy policy;

  /// Whether the last read that could have used the node was answered from the cache instead (offline).
  final ValueNotifier<bool> offline = ValueNotifier(false);

  String? _active;
  AccountCache? _open;
  Future<void> _chain = Future.value();

  /// Makes [accountId] the account the cache serves. Synchronous in effect: later reads and writes for any
  /// other account are refused straight away; the databases follow.
  void bind(String? accountId) {
    final id = (accountId == null || accountId.isEmpty) ? null : accountId;
    if (id == _active) return;
    _active = id;
    AccountScope.set(id);
    _enqueue(() async {
      final held = _open;
      if (held != null && held.accountId != id) {
        _open = null;
        await held.close();
      }
      // A device keeps one session: any other account's cache is an orphan once another signs in. (Signing
      // out by an expired token leaves the account's own cache for its next sign-in; a sign-out wipes it.)
      if (id != null) await backend.deleteAllExcept(id);
    });
  }

  /// Sign-out: closes and deletes the account's cache, and stops serving it.
  Future<void> wipe(String accountId) async {
    if (_active == accountId) {
      _active = null;
      AccountScope.set(null);
    }
    await _enqueue(() async {
      final held = _open;
      if (held != null && held.accountId == accountId) {
        _open = null;
        await held.close();
      }
      await backend.delete(accountId);
      await AccountFiles.delete(accountId);
    });
  }

  /// Forgets what is kept of [accountId], which stays signed in.
  Future<void> empty(String accountId) => _serial(() async {
    await (await _storeFor(accountId))?.clear();
    await AccountFiles.delete(accountId);
  });

  /// How many bytes of [accountId] are kept.
  Future<int> size(String accountId) async =>
      (await (await _storeFor(accountId))?.size() ?? 0) + await AccountFiles.size(accountId);

  Future<void> _writeChain = Future.value();

  /// Writes run one after another, in the order the answers arrived, so an older answer never lands over a newer one.
  Future<void> _serial(Future<void> Function() job) {
    final next = _writeChain.then((_) => job()).catchError((Object _) {});
    _writeChain = next;
    return next;
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final next = _chain.then((_) => job()).catchError((Object _) {});
    _chain = next;
    return next;
  }

  /// The open cache of [accountId], or null when that is not the bound account (or nothing can be opened).
  Future<AccountCache?> _storeFor(String accountId) async {
    if (_active != accountId) return null;
    await _chain;
    if (_active != accountId) return null;
    final held = _open;
    if (held != null && held.accountId == accountId) return held;
    final completer = Completer<AccountCache?>();
    unawaited(
      _enqueue(() async {
        if (_active != accountId) return completer.complete(null);
        try {
          final held2 = _open;
          if (held2 != null && held2.accountId == accountId) return completer.complete(held2);
          final opened = await backend.open(accountId);
          if (_active != accountId) {
            await opened.close();
            return completer.complete(null);
          }
          _open = opened;
          completer.complete(opened);
        } catch (_) {
          completer.complete(null);
        }
      }),
    );
    return completer.future;
  }

  bool handles(String namespace, String action) => policy.handles(namespace, action);

  /// Stable key of a request: the action and its body with keys in order.
  static String docKey(String namespace, String action, Map<String, dynamic> body) {
    final canon = jsonEncode(_canonical(body));
    return '$namespace.$action#${sha256.convert(utf8.encode(canon)).toString().substring(0, 20)}';
  }

  static Object? _canonical(Object? v) {
    if (v is Map) {
      final keys = v.keys.map((k) => '$k').toList()..sort();
      return {for (final k in keys) k: _canonical(v[k])};
    }
    if (v is List) return [for (final e in v) _canonical(e)];
    return v;
  }

  /// Keeps what the node answered to a read.
  Future<void> store(String accountId, String namespace, String action, Map<String, dynamic> body, Object? response) =>
      _serial(() => _store(accountId, namespace, action, body, response));

  Future<void> _store(
    String accountId,
    String namespace,
    String action,
    Map<String, dynamic> body,
    Object? response,
  ) async {
    try {
      final adapter = policy.logAdapter(namespace, action);
      if (adapter == null && !policy.isDoc(namespace, action)) return;
      final cache = await _storeFor(accountId);
      if (cache == null) return;
      offline.value = false;
      if (adapter == null) {
        await cache.putDoc(docKey(namespace, action, body), response, family: '$namespace.$action');
        return;
      }
      if (response is! Map) return;
      final resp = response.cast<String, dynamic>();
      final page = adapter.entries(resp);
      final chat = adapter.chatKey(body);
      final newest = adapter.isNewest(body);
      Map<String, dynamic> priorExtra = const {};
      if (!newest) priorExtra = (await cache.readLog(chat, limit: 1))?.extra ?? const {};
      await cache.applyPage(
        chat,
        page,
        newest: newest,
        hasMore: adapter.hasMore(resp),
        anchor: newest ? null : adapter.anchorOf(body, priorExtra),
        extra: adapter.extraOf(resp, page),
      );
    } catch (_) {
      // The cache never breaks a read.
    }
  }

  /// What the cache holds for this request, shaped like the node's answer; null when it holds none.
  /// [network]: the network failed and this is the answer the person gets instead.
  Future<Object?> recall(
    String accountId,
    String namespace,
    String action,
    Map<String, dynamic> body, {
    bool network = false,
  }) async {
    try {
      final adapter = policy.logAdapter(namespace, action);
      if (adapter == null && !policy.isDoc(namespace, action)) return null;
      final cache = await _storeFor(accountId);
      if (cache == null) return null;
      Object? out;
      if (adapter == null) {
        out = await cache.getDoc(docKey(namespace, action, body));
      } else {
        final chat = adapter.chatKey(body);
        final extra = (await cache.readLog(chat, limit: 1))?.extra ?? const {};
        final newest = adapter.isNewest(body);
        final anchor = newest ? null : adapter.anchorOf(body, extra);
        if (!newest && anchor == null) return null;
        final read = await cache.readLog(chat, before: anchor, limit: adapter.limitOf(body));
        out = read == null ? null : adapter.compose(read);
      }
      if (network && out != null) offline.value = true;
      return out;
    } catch (_) {
      return null;
    }
  }

  /// A write that changes what the cache holds in a way the next read would only find later.
  Future<void> noteWrite(String accountId, String namespace, String action, Map<String, dynamic> body) =>
      _serial(() => _noteWrite(accountId, namespace, action, body));

  Future<void> _noteWrite(String accountId, String namespace, String action, Map<String, dynamic> body) async {
    try {
      final key = '$namespace.$action';
      if (!_writes.contains(key)) return;
      final cache = await _storeFor(accountId);
      if (cache == null) return;
      switch (key) {
        case 'spaces.message_delete':
          await cache.removeMessageUnder('r:${body['space']}:', '${body['message']}');
        case 'users.dm_unsend':
          await cache.removeMessageUnder('d:', '${body['id']}');
        case 'users.dm_delete':
          await cache.dropLog(DmLogAdapter.dmKey(body['peer']));
          await cache.dropDocs('users.dm_threads');
        case 'spaces.room_delete':
          await cache.dropDocs('spaces.room_list');
          await cache.dropDocs('spaces.space_list');
        case 'spaces.space_delete' || 'spaces.leave':
          await cache.dropLogsUnder('r:${body['space']}:');
          await cache.dropDocs('spaces.space_list');
          await cache.dropDocs('spaces.space_list_all');
          await cache.dropDocs('spaces.room_list');
      }
    } catch (_) {}
  }

  static const _writes = {
    'spaces.message_delete',
    'users.dm_unsend',
    'users.dm_delete',
    'spaces.room_delete',
    'spaces.space_delete',
    'spaces.leave',
  };

  /// A live message of a bridged chat (from the node's update stream).
  Future<void> noteLiveMessenger(String accountId, String chatId, Object? message) =>
      _serial(() => _noteLive(accountId, chatId, message));

  Future<void> _noteLive(String accountId, String chatId, Object? message) async {
    try {
      final entry = const MessengerLogAdapter().entryOf(message);
      if (entry == null) return;
      final cache = await _storeFor(accountId);
      await cache?.upsertLive(MessengerLogAdapter.keyOf(chatId), entry);
    } catch (_) {}
  }

  /// The kept messenger messages that hold every word of [query] (in the text, the file's name or the sender's), newest
  /// first, with their chat's id. Read on the device from the encrypted cache: nothing is asked of the node.
  Future<List<(String, Map<String, dynamic>)>> searchMessenger(String accountId, String query, {int limit = 20}) async {
    if (foldForSearch(query).trim().isEmpty) return const [];
    try {
      final cache = await _storeFor(accountId);
      if (cache == null) return const [];
      final found = await cache.searchLogs(MessengerLogAdapter.keyOf(''), (m) {
        if (m['redacted'] == true || m['view_once'] == true) return false;
        final media = m['media'], sender = m['sender'];
        return holdsWords(
          '${m['body'] ?? ''} ${media is Map ? media['name'] ?? '' : ''} ${sender is Map ? sender['name'] ?? '' : ''}',
          query,
        );
      }, limit: limit);
      return [for (final (chat, e) in found) (chat, e.json)];
    } catch (_) {
      return const [];
    }
  }

  /// Whether [text] holds every word of [query], in any order.
  static bool holdsWords(String text, String query) {
    final folded = foldForSearch(text);
    return foldForSearch(query).split(' ').every(folded.contains);
  }

  /// Text as a search compares it: lower case, one kind of Persian/Arabic letters and digits, no diacritics or joiners.
  static String foldForSearch(String s) {
    final out = StringBuffer();
    for (final r in s.toLowerCase().runes) {
      if ((r >= 0x064B && r <= 0x065F) || r == 0x0640 || r == 0x200D) continue;
      out.writeCharCode(switch (r) {
        0x064A || 0x0649 => 0x06CC,
        0x0643 => 0x06A9,
        0x0629 => 0x0647,
        0x0622 || 0x0623 || 0x0625 => 0x0627,
        0x200C || 0x0A || 0x0D || 0x09 => 0x20,
        >= 0x06F0 && <= 0x06F9 => r - 0x06F0 + 0x30,
        >= 0x0660 && <= 0x0669 => r - 0x0660 + 0x30,
        _ => r,
      });
    }
    return out.toString();
  }

  /// A bridged chat the person left or cleared.
  Future<void> forgetMessengerChat(String accountId, String chatId) => _serial(() => _forgetChat(accountId, chatId));

  Future<void> _forgetChat(String accountId, String chatId) async {
    try {
      final cache = await _storeFor(accountId);
      await cache?.dropLog(MessengerLogAdapter.keyOf(chatId));
    } catch (_) {}
  }

  /// Closes the open database (app shutdown, tests). Nothing is deleted.
  Future<void> close() async {
    _active = null;
    await _enqueue(() async {
      final held = _open;
      _open = null;
      await held?.close();
    });
  }
}
