import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'secure_kv_store.dart';

/// The web build has no keychain. What it can do, and no more: values are AES-GCM encrypted with a
/// **non-extractable** key that lives in IndexedDB, and only the ciphertext goes to localStorage. Script
/// running on this page can still *use* the key, so this protects against someone reading the browser's
/// files or a backup, not against an XSS bug in the app.
const _db = 'decillion-local-messengers';

Future<T> _request<T extends JSAny?>(web.IDBRequest req) {
  final c = Completer<T>();
  req.onsuccess = ((web.Event _) => c.complete(req.result as T)).toJS;
  req.onerror = ((web.Event _) => c.completeError(StateError('IndexedDB failed'))).toJS;
  return c.future;
}

Future<web.IDBDatabase> _open() {
  final c = Completer<web.IDBDatabase>();
  final open = web.window.indexedDB.open(_db, 1);
  open.onupgradeneeded = ((web.Event _) => (open.result as web.IDBDatabase).createObjectStore('keys')).toJS;
  open.onsuccess = ((web.Event _) => c.complete(open.result as web.IDBDatabase)).toJS;
  open.onerror = ((web.Event _) => c.completeError(StateError('IndexedDB failed'))).toJS;
  return c.future;
}

Future<web.CryptoKey> _makeKey() async {
  final db = await _open();
  final have = await _request<JSAny?>(db.transaction('keys'.toJS, 'readonly').objectStore('keys').get('kek'.toJS));
  if (have != null) return have as web.CryptoKey;
  final fresh =
      await web.window.crypto.subtle
              .generateKey(
                <String, Object>{'name': 'AES-GCM', 'length': 256}.jsify() as JSObject,
                false,
                ['encrypt'.toJS, 'decrypt'.toJS].toJS,
              )
              .toDart
          as web.CryptoKey;
  await _request<JSAny?>(db.transaction('keys'.toJS, 'readwrite').objectStore('keys').put(fresh, 'kek'.toJS));
  return fresh;
}

Future<web.CryptoKey>? _key;
Future<web.CryptoKey> _kek() => _key ??= _makeKey();

String _slot(String k) => 'decillion.lm.$k';

JSObject _params(Uint8List iv, String aad) =>
    <String, Object>{
          'name': 'AES-GCM',
          'iv': iv.toJS,
          'additionalData': Uint8List.fromList(utf8.encode(aad)).toJS,
        }.jsify()
        as JSObject;

class WebCryptoKv implements SecureKV {
  @override
  Future<String?> get(String key) async {
    final raw = web.window.localStorage.getItem(_slot(key));
    if (raw == null || raw.isEmpty) return null;
    try {
      final all = base64Decode(raw);
      final plain =
          await web.window.crypto.subtle
                  .decrypt(
                    _params(Uint8List.sublistView(all, 0, 12), key),
                    await _kek(),
                    Uint8List.sublistView(all, 12).toJS,
                  )
                  .toDart
              as JSArrayBuffer;
      return utf8.decode(plain.toDart.asUint8List());
    } catch (_) {
      return null; // the key is gone (site data cleared in part): the account has to be connected again
    }
  }

  @override
  Future<void> set(String key, String value) async {
    final iv = Uint8List(12);
    web.window.crypto.getRandomValues(iv.toJS);
    final ct =
        (await web.window.crypto.subtle
                    .encrypt(_params(iv, key), await _kek(), Uint8List.fromList(utf8.encode(value)).toJS)
                    .toDart
                as JSArrayBuffer)
            .toDart
            .asUint8List();
    web.window.localStorage.setItem(_slot(key), base64Encode([...iv, ...ct]));
  }

  @override
  Future<void> del(String key) async => web.window.localStorage.removeItem(_slot(key));
}

SecureKV createSecureKv() => WebCryptoKv();
