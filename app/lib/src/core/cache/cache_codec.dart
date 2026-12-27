import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:sembast/sembast.dart';

/// Encrypts every record the cache writes (AES-256-GCM, a fresh nonce per record, key kept in the system
/// keychain). Sembast's codec hook is synchronous, so this uses the pure-Dart cipher's sync methods.
SembastCodec encryptedCacheCodec(List<int> key) =>
    SembastCodec(signature: 'buddy-cache-aes256gcm-v1', codec: _AesGcmCodec(key));

/// A new 256-bit key, base64.
String newCacheKey([Random? random]) {
  final r = random ?? Random.secure();
  return base64.encode(Uint8List.fromList([for (var i = 0; i < 32; i++) r.nextInt(256)]));
}

class _AesGcmCodec extends Codec<Object?, String> {
  _AesGcmCodec(List<int> key) : _key = SecretKeyData(key), _rng = Random.secure();

  final SecretKeyData _key;
  final Random _rng;
  static final _aes = DartAesGcm.with256bits();

  @override
  Converter<Object?, String> get encoder => _Enc(this);
  @override
  Converter<String, Object?> get decoder => _Dec(this);

  String seal(Object? value) {
    final nonce = [for (var i = 0; i < 12; i++) _rng.nextInt(256)];
    final box = _aes.encryptSync(utf8.encode(json.encode(value)), secretKeyData: _key, nonce: nonce);
    return base64.encode([...box.nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  Object? open(String text) {
    final all = base64.decode(text);
    final box = SecretBox(
      all.sublist(12, all.length - 16),
      nonce: all.sublist(0, 12),
      mac: Mac(all.sublist(all.length - 16)),
    );
    return json.decode(utf8.decode(_aes.decryptSync(box, secretKeyData: _key)));
  }
}

class _Enc extends Converter<Object?, String> {
  _Enc(this.c);
  final _AesGcmCodec c;
  @override
  String convert(Object? input) => c.seal(input);
}

class _Dec extends Converter<String, Object?> {
  _Dec(this.c);
  final _AesGcmCodec c;
  @override
  Object? convert(String input) => c.open(input);
}
