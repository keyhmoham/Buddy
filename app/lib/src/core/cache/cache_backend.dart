import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:sembast/sembast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_cache.dart';

/// Where the per-account databases live and how they are removed. One database per account, named by a
/// hash of the account id; nothing is ever shared between accounts.
abstract class CacheBackend {
  Future<AccountCache> open(String accountId);

  /// Deletes an account's database (sign-out).
  Future<void> delete(String accountId);

  /// Deletes every database but [accountId]'s: this device keeps one session, so another account's cache
  /// is orphaned the moment the session is another account's.
  Future<void> deleteAllExcept(String? accountId);
}

/// Remembers which databases exist (the web cannot list IndexedDB, and a listing is not needed on disk).
abstract class DbRegistry {
  Future<Set<String>> load();
  Future<void> save(Set<String> names);
}

class PrefsDbRegistry implements DbRegistry {
  static const _key = 'buddy.cache.dbs';
  @override
  Future<Set<String>> load() async => ((await SharedPreferences.getInstance()).getStringList(_key) ?? const []).toSet();
  @override
  Future<void> save(Set<String> names) async =>
      (await SharedPreferences.getInstance()).setStringList(_key, names.toList());
}

class MemoryDbRegistry implements DbRegistry {
  Set<String> _names = {};
  @override
  Future<Set<String>> load() async => {..._names};
  @override
  Future<void> save(Set<String> names) async => _names = {...names};
}

typedef CodecFor = FutureOr<SembastCodec?> Function();

class SembastBackend implements CacheBackend {
  SembastBackend({
    required this.factory,
    required this.location,
    DbRegistry? registry,
    this.codec,
    this.limits = const CacheLimits(),
  }) : registry = registry ?? MemoryDbRegistry();

  final DatabaseFactory factory;

  /// The database's path (a file on disk, a name in IndexedDB).
  final FutureOr<String> Function(String name) location;
  final DbRegistry registry;
  final CodecFor? codec;
  final CacheLimits limits;

  /// The database name of an account: a hash, so neither the id nor the handle is on disk.
  static String nameOf(String accountId) =>
      'buddy_cache_${sha256.convert(accountId.codeUnits).toString().substring(0, 24)}';

  @override
  Future<AccountCache> open(String accountId) async {
    final name = nameOf(accountId);
    final path = await location(name);
    final c = await codec?.call();
    Future<Database> go() => factory.openDatabase(path, codec: c);
    Database db;
    try {
      db = await go();
    } catch (_) {
      // A database the key cannot read (the key was lost) or a damaged file: it is only a cache, start over.
      try {
        await factory.deleteDatabase(path);
      } catch (_) {}
      db = await go();
    }
    await registry.save({...await registry.load(), name});
    return AccountCache(accountId, db, limits: limits);
  }

  @override
  Future<void> delete(String accountId) => _deleteNamed(nameOf(accountId));

  @override
  Future<void> deleteAllExcept(String? accountId) async {
    final keep = accountId == null ? null : nameOf(accountId);
    for (final n in await registry.load()) {
      if (n != keep) await _deleteNamed(n);
    }
  }

  Future<void> _deleteNamed(String name) async {
    try {
      await factory.deleteDatabase(await location(name));
    } catch (_) {}
    await registry.save({...await registry.load()}..remove(name));
  }
}

/// A backend that is made when first needed (the keychain and the folders are asked for asynchronously).
/// Where none can be made (no keychain) every call fails and the app runs without an offline cache.
class LazyCacheBackend implements CacheBackend {
  LazyCacheBackend(this._make);
  final Future<CacheBackend?> Function() _make;
  Future<CacheBackend?>? _backend;

  Future<CacheBackend> _get() async {
    final b = await (_backend ??= _make());
    if (b == null) throw StateError('no offline cache on this device');
    return b;
  }

  @override
  Future<AccountCache> open(String accountId) async => (await _get()).open(accountId);
  @override
  Future<void> delete(String accountId) async => (await _get()).delete(accountId);
  @override
  Future<void> deleteAllExcept(String? accountId) async => (await _get()).deleteAllExcept(accountId);
}
