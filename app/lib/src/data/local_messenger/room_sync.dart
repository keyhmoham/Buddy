import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// What of a local chat the Decillion node may know — and only this. No message, no sender, no preview, no avatar:
///
///   id          opaque (HMAC of the account and the network's own chat id, keyed by a key that never leaves the device)
///   network     the platform id
///   kind        dm | group | channel
///   activity_at the last activity, to the minute
///   title       the chat's name, sealed with XChaCha20-Poly1305 under a device key: the node stores it but cannot read it
class RoomEntry {
  const RoomEntry({
    required this.id,
    required this.network,
    required this.kind,
    required this.activityAt,
    required this.title,
  });
  final String id;
  final String network;
  final String kind;
  final int activityAt;
  final String title;
  Map<String, Object?> toJson() => {
    'id': id,
    'network': network,
    'kind': kind,
    'activity_at': activityAt,
    'title': title,
  };
}

const chatIdPrefix = 'lc_';
bool isLocalChat(String? chatId) => chatId != null && chatId.startsWith(chatIdPrefix);

Uint8List _sub(Uint8List key, String label) =>
    Uint8List.fromList(crypto.Hmac(crypto.sha256, key).convert(utf8.encode(label)).bytes);
String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

/// The opaque id of one chat of one account. Stable across launches (the key is kept), unguessable without the key.
String chatIdOf(Uint8List deviceKey, String account, String native) =>
    chatIdPrefix +
    _hex(
      crypto.Hmac(crypto.sha256, _sub(deviceKey, 'chat-id')).convert(utf8.encode('$account\n$native')).bytes,
    ).substring(0, 32);

final _aead = Xchacha20.poly1305Aead();

/// `nonce(24) ‖ ciphertext ‖ tag(16)`, base64, with the chat id as associated data.
Future<String> sealTitle(Uint8List deviceKey, String id, String title, Uint8List nonce) async {
  final box = await _aead.encrypt(
    utf8.encode(title),
    secretKey: SecretKey(_sub(deviceKey, 'title')),
    nonce: nonce,
    aad: utf8.encode(id),
  );
  return base64Encode([...nonce, ...box.cipherText, ...box.mac.bytes]);
}

@visibleForTesting
Future<String?> openTitle(Uint8List deviceKey, String id, String sealed) async {
  try {
    final all = base64Decode(sealed);
    final box = SecretBox(
      all.sublist(24, all.length - 16),
      nonce: all.sublist(0, 24),
      mac: Mac(all.sublist(all.length - 16)),
    );
    return utf8.decode(await _aead.decrypt(box, secretKey: SecretKey(_sub(deviceKey, 'title')), aad: utf8.encode(id)));
  } catch (_) {
    return null;
  }
}

/// The few fields of a chat a sync reads.
class SyncChat {
  const SyncChat({
    required this.id,
    required this.platform,
    required this.kind,
    required this.activityAt,
    required this.title,
  });
  final String id;
  final String platform;
  final String kind;
  final int activityAt;
  final String title;
}

/// What a sync sends: the entries that changed since the last one, and the ids that are gone.
class RoomSyncPlan {
  const RoomSyncPlan({required this.upsert, required this.remove, required this.known});
  final List<RoomEntry> upsert;
  final List<String> remove;

  /// id → fingerprint of every chat now known, to remember once the node has accepted the sync.
  final Map<String, String> known;
}

/// Stays on the device: it says whether an entry changed (the sealed title is random each time, so it cannot).
String _fingerprint(SyncChat c) =>
    '${c.platform}|${c.kind}|${c.activityAt ~/ 60000}|${_hex(crypto.sha256.convert(utf8.encode(c.title)).bytes).substring(0, 16)}';

Future<RoomSyncPlan> planSync(
  List<SyncChat> chats,
  Map<String, String> sent,
  Uint8List deviceKey,
  Uint8List Function(int n) random,
) async {
  final known = <String, String>{};
  final upsert = <RoomEntry>[];
  for (final c in chats) {
    final fp = _fingerprint(c);
    known[c.id] = fp;
    if (sent[c.id] != fp) {
      upsert.add(
        RoomEntry(
          id: c.id,
          network: c.platform,
          kind: c.kind,
          activityAt: c.activityAt ~/ 60000 * 60000,
          title: await sealTitle(deviceKey, c.id, c.title, random(24)),
        ),
      );
    }
  }
  return RoomSyncPlan(
    upsert: upsert,
    remove: [
      for (final id in sent.keys)
        if (!known.containsKey(id)) id,
    ],
    known: known,
  );
}

/// Cryptographically secure random bytes.
Uint8List secureRandom(int n) {
  final r = Random.secure();
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}
