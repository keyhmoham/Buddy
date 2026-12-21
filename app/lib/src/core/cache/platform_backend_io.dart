import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

import '../../features/local_messenger/secure_kv.dart';
import 'cache_backend.dart';
import 'cache_codec.dart';

const _keyName = 'buddy.cache.key';

/// The device's cache: files in the app's private support folder, encrypted with a key in the keychain.
/// Where the keychain cannot be used the backend is null and the app simply runs without an offline cache
/// (an unencrypted copy of private messages on disk is not a fallback).
Future<CacheBackend?> createPlatformBackend() async {
  try {
    final kv = createSecureKv();
    var key = await kv.get(_keyName);
    if (key == null || key.isEmpty) {
      key = newCacheKey();
      await kv.set(_keyName, key);
    }
    final bytes = base64.decode(key);
    final dir = '${(await getApplicationSupportDirectory()).path}/buddy_cache';
    return SembastBackend(
      factory: databaseFactoryIo,
      location: (name) async {
        await Directory(dir).create(recursive: true);
        return '$dir/$name.db';
      },
      registry: PrefsDbRegistry(),
      codec: () => encryptedCacheCodec(bytes),
    );
  } catch (_) {
    return null;
  }
}
