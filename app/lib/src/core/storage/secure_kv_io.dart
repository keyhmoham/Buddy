import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/local_messenger/protocol.dart';

/// The system keychain (iOS Keychain, Android Keystore-backed storage), readable only after the first
/// unlock and never backed up to another device. A long value is split in pieces: a keychain item is
/// meant for small secrets.
const _chunk = 1800;
final _head = RegExp(r'^\u0000chunks:(\d+)$');

class KeychainKv implements SecureKV {
  KeychainKv([FlutterSecureStorage? s])
      : _s = s ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
              mOptions: MacOsOptions(accessibility: KeychainAccessibility.unlocked_this_device),
            );
  final FlutterSecureStorage _s;

  @override
  Future<String?> get(String key) async {
    final head = await _s.read(key: key);
    if (head == null) return null;
    final m = _head.firstMatch(head);
    if (m == null) return head;
    final out = StringBuffer();
    for (var i = 0; i < int.parse(m.group(1)!); i++) {
      out.write(await _s.read(key: '$key.c$i') ?? '');
    }
    return out.toString();
  }

  @override
  Future<void> set(String key, String value) async {
    await del(key);
    if (value.length <= _chunk) return _s.write(key: key, value: value);
    final n = (value.length / _chunk).ceil();
    for (var i = 0; i < n; i++) {
      await _s.write(key: '$key.c$i', value: value.substring(i * _chunk, ((i + 1) * _chunk).clamp(0, value.length)));
    }
    await _s.write(key: key, value: '\u0000chunks:$n');
  }

  @override
  Future<void> del(String key) async {
    final head = await _s.read(key: key);
    final m = head == null ? null : _head.firstMatch(head);
    if (m != null) {
      for (var i = 0; i < int.parse(m.group(1)!); i++) {
        await _s.delete(key: '$key.c$i');
      }
    }
    await _s.delete(key: key);
  }
}

SecureKV createSecureKv() => KeychainKv();
