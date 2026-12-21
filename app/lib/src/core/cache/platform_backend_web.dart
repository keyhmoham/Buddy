import 'dart:convert';

import 'package:sembast_web/sembast_web.dart';

import '../../features/local_messenger/secure_kv.dart';
import 'cache_backend.dart';
import 'cache_codec.dart';

const _keyName = 'buddy.cache.key';

/// The browser's cache: IndexedDB, encrypted with a key held (non-extractable) by the browser's own
/// secure store. Like the sessions, this protects the browser's files, not script running on the page.
Future<CacheBackend?> createPlatformBackend() async {
  try {
    final kv = createSecureKv();
    var key = await kv.get(_keyName);
    if (key == null || key.isEmpty) {
      key = newCacheKey();
      await kv.set(_keyName, key);
    }
    final bytes = base64.decode(key);
    return SembastBackend(
      factory: databaseFactoryWeb,
      location: (name) => name,
      registry: PrefsDbRegistry(),
      codec: () => encryptedCacheCodec(bytes),
    );
  } catch (_) {
    return null;
  }
}
