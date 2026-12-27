import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../core/storage/secure_kv_store.dart';
import 'host_policy.dart';
import 'protocol.dart';

const assetChunk = 384 * 1024;
const maxResponseBytes = 12 * 1024 * 1024;
const maxSockets = 4;
const maxStoreValue = 256 * 1024;

/// The compiled core a plugin's manifest names, read once by the host (verified against its hash) and handed to the sandbox in pieces.
class AssetSource {
  const AssetSource(this.name, this.bytes);
  final String name;
  final Future<Uint8List> Function() bytes;
}

final _keyShape = RegExp(r'^[a-zA-Z0-9._-]{1,64}$');

/// What a plugin can ask of the device, and nothing else. One broker per plugin instance (= per
/// account): its fetches and sockets are checked against the manifest's hosts, and its storage is a
/// namespace of its own.
class Broker {
  Broker({
    required PluginManifest manifest,
    required this.account,
    required this.net,
    required this.kv,
    required this.asset,
    required this.pushSocket,
  }) : policy = NetPolicy(net: manifest.net, dynamicHosts: manifest.dynamicHosts);

  final NetPolicy policy;
  final String account;
  final DeviceNet net;
  final SecureKV kv;
  final AssetSource? asset;

  /// A socket event for the plugin: `{id, ev: open|message|close|error, data?, binary?, code?}`.
  final void Function(Map<String, Object?> event) pushSocket;
  final _sockets = <int, DeviceSocket>{};
  var _nextSocket = 1;

  String _key(Object? k) {
    if (k is! String || !_keyShape.hasMatch(k)) throw StateError('bad storage key');
    return 'lm.$account.$k';
  }

  Future<Object?> handle(String method, Object? params) async {
    final p = params is Map ? params : const <Object?, Object?>{};
    switch (method) {
      case 'net.fetch':
        return _fetch(p);
      case 'ws.open':
        return _open('${p['url']}', p['protocols'] is List ? [for (final x in p['protocols'] as List) '$x'] : null);
      case 'ws.send':
        final s = _sockets[p['id']];
        if (s == null) throw StateError('no such socket');
        s.send(p['b64'] != null && '${p['b64']}'.isNotEmpty ? base64Decode('${p['b64']}') : '${p['text'] ?? ''}');
        return null;
      case 'ws.close':
        _sockets.remove(p['id'])?.close();
        return null;
      case 'store.get':
        return kv.get(_key(p['key']));
      case 'store.set':
        final v = '${p['value'] ?? ''}';
        if (v.length > maxStoreValue) throw StateError('value too large');
        final key = _key(p['key']);
        await _index('${p['key']}', add: true);
        await kv.set(key, v);
        return null;
      case 'store.del':
        await kv.del(_key(p['key']));
        await _index('${p['key']}', add: false);
        return null;
      case 'asset.meta':
        final b = await _assetBytes(p['name']);
        return {'size': b.length, 'chunks': (b.length / assetChunk).ceil()};
      case 'asset.chunk':
        final b = await _assetBytes(p['name']);
        final i = p['index'];
        if (i is! int || i < 0 || i * assetChunk >= b.length) throw StateError('no such chunk');
        final end = (i + 1) * assetChunk;
        return base64Encode(Uint8List.sublistView(b, i * assetChunk, end > b.length ? b.length : end));
      case 'host.allow':
        return policy.allow('${p['url']}');
      default:
        throw StateError('unknown method $method');
    }
  }

  Future<Uint8List> _assetBytes(Object? name) {
    // Only the file the manifest names, so a plugin cannot read anything else the app ships.
    final a = asset;
    if (a == null || name != a.name) return Future.error(StateError('no such asset'));
    return a.bytes();
  }

  Future<Object?> _fetch(Map<Object?, Object?> p) async {
    final url = '${p['url']}';
    policy.check(url, wantWs: false);
    final method = '${p['method'] ?? 'GET'}'.toUpperCase();
    final headers = <String, String>{
      if (p['headers'] is Map)
        for (final e in (p['headers'] as Map).entries) '${e.key}': '${e.value}',
    };
    Uint8List? body;
    if (p['bodyB64'] != null && '${p['bodyB64']}'.isNotEmpty) {
      body = base64Decode('${p['bodyB64']}');
    } else if (p['body'] != null) {
      body = Uint8List.fromList(utf8.encode('${p['body']}'));
    }
    final ms = p['timeoutMs'] is num ? (p['timeoutMs'] as num).toInt() : 30000;
    final res = await net.fetch(
      url,
      method: method,
      headers: headers,
      body: body,
      timeout: Duration(milliseconds: ms.clamp(1, 120000)),
    );
    if (res.body.length > maxResponseBytes) throw StateError('response too large');
    return {
      'status': res.status,
      'statusText': res.statusText,
      'headers': {for (final e in res.headers.entries) e.key.toLowerCase(): e.value},
      'bodyB64': base64Encode(res.body),
    };
  }

  int _open(String url, List<String>? protocols) {
    policy.check(url, wantWs: true);
    if (_sockets.length >= maxSockets) throw StateError('too many sockets');
    final id = _nextSocket++;
    final s = net.openSocket(url, protocols);
    _sockets[id] = s;
    s.listen(
      onOpen: () => pushSocket({'id': id, 'ev': 'open'}),
      onMessage: (data) {
        if (data is String) {
          pushSocket({'id': id, 'ev': 'message', 'data': data});
        } else if (data is List<int>) {
          pushSocket({'id': id, 'ev': 'message', 'data': base64Encode(data), 'binary': true});
        }
      },
      onError: () => pushSocket({'id': id, 'ev': 'error'}),
      onClose: (code) {
        _sockets.remove(id);
        pushSocket({'id': id, 'ev': 'close', 'code': code});
      },
    );
    return id;
  }

  /// The names this account's plugin has stored, kept so that disconnecting can delete every one (secure storage cannot list).
  Future<void> _index(String name, {required bool add}) async {
    final idx = 'lm.$account._idx';
    final names = <String>{for (final n in (jsonDecode(await kv.get(idx) ?? '[]') as List)) '$n'};
    if (add == names.contains(name)) return;
    add ? names.add(name) : names.remove(name);
    await kv.set(idx, jsonEncode(names.toList()));
  }

  /// Delete everything this account's plugin stored: its session, its keys, the index.
  Future<void> wipe() async {
    final idx = 'lm.$account._idx';
    for (final name in (jsonDecode(await kv.get(idx) ?? '[]') as List)) {
      await kv.del(_key('$name'));
    }
    await kv.del(idx);
  }

  /// Drop everything the plugin had open (sandbox closed).
  void dispose() {
    for (final s in _sockets.values) {
      try {
        s.close();
      } catch (_) {
        // already closed
      }
    }
    _sockets.clear();
  }
}

/// A storage namespace per Decillion account. Sessions live on the device, not in an account, so
/// without this a second person signing in on the same phone would be handed the first one's sessions.
SecureKV namespacedKv(SecureKV kv, String prefix) {
  if (!RegExp(r'^[A-Za-z0-9._-]{4,64}$').hasMatch(prefix)) throw ArgumentError('bad namespace');
  return _Namespaced(kv, prefix);
}

class _Namespaced implements SecureKV {
  _Namespaced(this._kv, this._p);
  final SecureKV _kv;
  final String _p;
  @override
  Future<String?> get(String key) => _kv.get('$_p.$key');
  @override
  Future<void> set(String key, String value) => _kv.set('$_p.$key', value);
  @override
  Future<void> del(String key) => _kv.del('$_p.$key');
}
