import 'dart:convert';
import 'dart:typed_data';

import 'package:buddy/src/core/storage/secure_kv_store.dart';
import 'package:buddy/src/data/local_messenger/broker.dart';
import 'package:buddy/src/data/local_messenger/host_policy.dart';
import 'package:buddy/src/data/local_messenger/protocol.dart';
import 'package:buddy/src/data/local_messenger/room_sync.dart';
import 'package:buddy/src/data/local_messenger/rpc.dart';
import 'package:buddy/src/data/local_messenger/sandbox_html.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

class MemKv implements SecureKV {
  final map = <String, String>{};
  @override
  Future<String?> get(String key) async => map[key];
  @override
  Future<void> set(String key, String value) async => map[key] = value;
  @override
  Future<void> del(String key) async => map.remove(key);
}

class FakeSocket implements DeviceSocket {
  final sent = <Object>[];
  bool closed = false;
  late void Function() open;
  late void Function(Object) message;
  @override
  void send(Object data) => sent.add(data);
  @override
  void close() => closed = true;
  @override
  void listen({
    required void Function() onOpen,
    required void Function(Object data) onMessage,
    required void Function(int? code) onClose,
    required void Function() onError,
  }) {
    open = onOpen;
    message = onMessage;
  }
}

class FakeNet implements DeviceNet {
  final fetched = <String>[];
  final sockets = <FakeSocket>[];
  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) async {
    fetched.add('$method $url');
    return FetchResult(200, 'OK', {'Content-Type': 'text/plain'}, Uint8List.fromList(utf8.encode('hi')));
  }

  @override
  DeviceSocket openSocket(String url, List<String>? protocols) => FakeSocket()..also(sockets.add);
}

extension<T> on T {
  void also(void Function(T) f) => f(this);
}

PluginManifest manifest({
  List<String> net = const ['bsky.social', '*.bsky.network'],
  bool dynamic = false,
  Map<String, dynamic>? wasm,
}) => PluginManifest.fromJson({
  'id': 'p',
  'network': 'p',
  'name': 'P',
  'version': '1',
  'net': net,
  'dynamicHosts': dynamic,
  'web': 'yes',
  'wasm': ?wasm,
});

class Loop implements Transport {
  Loop(this.out);
  final void Function(String) out;
  void Function(String)? _l;
  @override
  void post(String m) => out(m);
  @override
  void onMessage(void Function(String) l) => _l = l;
  @override
  void onDead(void Function() l) {}
  @override
  void close() {}
  void receive(String m) => _l?.call(m);
}

void main() {
  test('host patterns', () {
    expect(hostMatches('bsky.social', ['bsky.social']), isTrue);
    expect(hostMatches('a.b.bsky.network', ['*.bsky.network']), isTrue);
    expect(hostMatches('bsky.network', ['*.bsky.network']), isFalse, reason: 'never the bare domain');
    expect(hostMatches('evilbsky.social', ['bsky.social']), isFalse);
    expect(isPublicHost('chat.example.org'), isTrue);
    for (final h in [
      'localhost',
      '10.0.0.1',
      '127.0.0.1',
      'printer.local',
      'intranet',
      '[::1]',
      'a.example',
      'host:80',
    ]) {
      expect(isPublicHost(h), isFalse, reason: h);
    }
    expect(parseUrl('https://user@evil.com/'), isNull);
    expect(parseUrl('http://a.com/'), isNull);
    expect(parseUrl('wss://A.com:8443/x')?.host, 'a.com');
  });

  test('NetPolicy allows the manifest hosts and what a trusting plugin adds, nothing else', () {
    final p = NetPolicy(net: ['bsky.social'], dynamicHosts: true);
    p.check('https://bsky.social/x', wantWs: false);
    expect(() => p.check('https://evil.com/', wantWs: false), throwsA(isA<StateError>()));
    expect(() => p.check('wss://bsky.social/', wantWs: false), throwsA(isA<StateError>()));
    expect(() => p.check('https://bsky.social/', wantWs: true), throwsA(isA<StateError>()));
    expect(() => p.allow('https://127.0.0.1/'), throwsA(isA<StateError>()));
    p.allow('https://zulip.example.org');
    p.check('https://zulip.example.org/api', wantWs: false);
    expect(() => NetPolicy(net: [], dynamicHosts: false).allow('https://a.example.org'), throwsA(isA<StateError>()));
  });

  test('bundle trust: hash for bundled, signature for everything else', () async {
    final m = manifest();
    const src = 'console.log(1)';
    final good = PluginBundle(manifest: m, source: src, sha256: sha256Hex(src));
    expect(await verifyBundle(good, []), isNull);
    expect(await verifyBundle(PluginBundle(manifest: m, source: 'x', sha256: sha256Hex(src)), []), TrustFailure.hash);
    expect(
      await verifyBundle(PluginBundle(manifest: m, source: src, sha256: sha256Hex(src), bundled: false), []),
      TrustFailure.signatureMissing,
    );
    final algo = Ed25519();
    final pair = await algo.newKeyPair();
    final pub = (await pair.extractPublicKey()).bytes;
    String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    final sig = await algo.sign(bundleDigest(m.raw, sha256Hex(src)), keyPair: pair);
    final remote = PluginBundle(
      manifest: m,
      source: src,
      sha256: sha256Hex(src),
      signature: hex(sig.bytes),
      bundled: false,
    );
    expect(await verifyBundle(remote, [hex(pub)]), isNull);
    expect(await verifyBundle(remote, [hex(List.filled(32, 1))]), TrustFailure.signature);
  });

  test('the sandbox page allows exactly its two scripts, and a plugin cannot close its own tag', () {
    final html = sandboxHtml('RUNTIME();', 'var a="</script><img>";<!-- x', wasm: true);
    expect(html, contains("connect-src 'none'"));
    expect(html, contains("'wasm-unsafe-eval'"));
    expect(RegExp("'sha256-").allMatches(html).length, 2);
    expect('</script'.allMatches(html).length, 2, reason: 'only the two real closing tags');
    expect(sandboxHtml('R', 'x'), isNot(contains('wasm-unsafe-eval')));
  });

  group('Broker', () {
    late MemKv kv;
    late FakeNet net;
    late List<Map<String, Object?>> pushed;
    late Broker b;
    setUp(() {
      kv = MemKv();
      net = FakeNet();
      pushed = [];
      b = Broker(manifest: manifest(), account: 'acct1', net: net, kv: kv, asset: null, pushSocket: pushed.add);
    });

    test('fetch goes only to allowed hosts and returns the body in base64', () async {
      final r = await b.handle('net.fetch', {'url': 'https://bsky.social/x', 'method': 'post', 'body': 'x'}) as Map;
      expect(net.fetched, ['POST https://bsky.social/x']);
      expect(base64Decode(r['bodyB64'] as String), utf8.encode('hi'));
      expect((r['headers'] as Map)['content-type'], 'text/plain');
      await expectLater(b.handle('net.fetch', {'url': 'https://evil.com/'}), throwsA(isA<StateError>()));
      expect(net.fetched.length, 1);
    });

    test('sockets: wss only to allowed hosts, a limit, events relayed', () async {
      final id = await b.handle('ws.open', {'url': 'wss://x.bsky.network/s'}) as int;
      net.sockets.single.open();
      net.sockets.single.message('hello');
      net.sockets.single.message(Uint8List.fromList([1, 2]));
      expect(pushed.map((e) => e['ev']), ['open', 'message', 'message']);
      expect(pushed.last['binary'], true);
      await b.handle('ws.send', {'id': id, 'text': 'x'});
      expect(net.sockets.single.sent, ['x']);
      await expectLater(b.handle('ws.open', {'url': 'wss://evil.com'}), throwsA(isA<StateError>()));
      for (var i = 0; i < 3; i++) {
        await b.handle('ws.open', {'url': 'wss://x.bsky.network/s'});
      }
      await expectLater(b.handle('ws.open', {'url': 'wss://x.bsky.network/s'}), throwsA(isA<StateError>()));
      b.dispose();
      expect(net.sockets.every((s) => s.closed), isTrue);
    });

    test('storage is a namespace per account, with a bad key refused, and wipe deletes everything', () async {
      await b.handle('store.set', {'key': 'session', 'value': 's'});
      await b.handle('store.set', {'key': 'k2', 'value': 'v'});
      expect(kv.map['lm.acct1.session'], 's');
      expect(await b.handle('store.get', {'key': 'session'}), 's');
      await expectLater(b.handle('store.get', {'key': '../x'}), throwsA(isA<StateError>()));
      await expectLater(
        b.handle('store.set', {'key': 'a', 'value': 'x' * (maxStoreValue + 1)}),
        throwsA(isA<StateError>()),
      );
      await b.wipe();
      expect(kv.map, isEmpty);
    });

    test('assets: only the file the manifest names, in chunks', () async {
      final bytes = Uint8List.fromList(List.generate(assetChunk + 10, (i) => i % 251));
      final w = Broker(
        manifest: manifest(),
        account: 'a',
        net: net,
        kv: kv,
        asset: AssetSource('core.wasm', () async => bytes),
        pushSocket: pushed.add,
      );
      expect(await w.handle('asset.meta', {'name': 'core.wasm'}), {'size': bytes.length, 'chunks': 2});
      expect(
        base64Decode(await w.handle('asset.chunk', {'name': 'core.wasm', 'index': 1}) as String),
        bytes.sublist(assetChunk),
      );
      await expectLater(w.handle('asset.meta', {'name': 'other'}), throwsA(isA<StateError>()));
      await expectLater(w.handle('asset.chunk', {'name': 'core.wasm', 'index': 2}), throwsA(isA<StateError>()));
      await expectLater(b.handle('asset.meta', {'name': 'core.wasm'}), throwsA(isA<StateError>()));
    });

    test('an unknown method is refused', () async {
      await expectLater(b.handle('fs.read', {}), throwsA(isA<StateError>()));
    });
  });

  test('RpcPeer: requests, errors, timeouts, events, close', () async {
    final toHost = <String>[];
    late final Loop hostSide;
    final events = <String>[];
    hostSide = Loop(toHost.add);
    final host = RpcPeer(
      hostSide,
      (m, p) async => m == 'boom' ? throw StateError('no') : {'echo': p},
      (n, d) => events.add('$n:$d'),
    );
    // The plugin side answers the host's request by writing the response back.
    final f = host.request<Map<dynamic, dynamic>>('connect', {'a': 1});
    final req = jsonDecode(toHost.single) as Map;
    expect(req['m'], 'connect');
    hostSide.receive(
      jsonEncode({
        'k': 'res',
        'id': req['id'],
        'ok': true,
        'v': {'x': 1},
      }),
    );
    expect(await f, {'x': 1});
    // A request from the plugin is answered through the handler; a throwing one answers an error.
    toHost.clear();
    hostSide.receive(jsonEncode({'k': 'req', 'id': 7, 'm': 'boom'}));
    await Future<void>.delayed(Duration.zero);
    expect(jsonDecode(toHost.single), containsPair('ok', false));
    hostSide.receive(jsonEncode({'k': 'ev', 'n': 'chat', 'd': 1}));
    expect(events, ['chat:1']);
    hostSide.receive('not json');
    hostSide.receive(jsonEncode({'k': 'req', 'id': 'x', 'm': 'a'})); // a bad id is ignored
    final slow = host.request<Object?>('slow', null, const Duration(milliseconds: 20));
    await expectLater(slow, throwsA(isA<RpcError>()));
    final pending = host.request<Object?>('later');
    host.close();
    await expectLater(pending, throwsA(isA<RpcError>()));
    await expectLater(host.request<Object?>('after'), throwsA(isA<RpcError>()));
  });

  test('room sync sends opaque ids and sealed titles, and only what changed', () async {
    final key = Uint8List.fromList(List.generate(32, (i) => i));
    final id = chatIdOf(key, 'acct', 'native-1');
    expect(id, matches(RegExp(r'^lc_[0-9a-f]{32}$')));
    expect(chatIdOf(key, 'acct', 'native-1'), id);
    expect(chatIdOf(key, 'acct2', 'native-1'), isNot(id));
    expect(chatIdOf(Uint8List(32), 'acct', 'native-1'), isNot(id));
    final sealed = await sealTitle(key, id, 'Alice Secret', secureRandom(24));
    expect(sealed, isNot(contains('Alice')));
    expect(await openTitle(key, id, sealed), 'Alice Secret');
    expect(await openTitle(key, 'lc_other', sealed), isNull, reason: 'bound to its chat');
    expect(await openTitle(Uint8List(32), id, sealed), isNull);
    final chats = [SyncChat(id: id, platform: 'bluesky', kind: 'dm', activityAt: 125000, title: 'Alice Secret')];
    var plan = await planSync(chats, {}, key, secureRandom);
    expect(plan.upsert.single.activityAt, 120000, reason: 'to the minute');
    expect(jsonEncode(plan.upsert.map((e) => e.toJson()).toList()), isNot(contains('Alice')));
    plan = await planSync(chats, plan.known, key, secureRandom);
    expect(plan.upsert, isEmpty);
    plan = await planSync([], plan.known, key, secureRandom);
    expect(plan.remove, [id]);
  });
}
