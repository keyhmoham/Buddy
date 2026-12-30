import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:tooti/src/core/cache/account_cache.dart';
import 'package:tooti/src/core/cache/cache_backend.dart';
import 'package:tooti/src/core/cache/cache_codec.dart';
import 'package:tooti/src/core/cache/read_cache.dart';
import 'package:tooti/src/core/network/api_client.dart';
import 'package:tooti/src/core/network/session_store.dart';

Session _session(String id) => Session(accountId: id, handle: id, token: 'tok-$id', privateKey: '', publicKey: '');

/// A fake node: answers by `namespace/action`, can be switched offline, counts calls.
class _Node {
  final Map<String, Object? Function(Map<String, dynamic> body)> routes = {};
  bool offline = false;
  int calls = 0;

  MockClient get client => MockClient((req) async {
    calls++;
    if (offline) throw http.ClientException('no route to host');
    final parts = req.url.path.split('/'); // /v1/ns/action
    final body = (jsonDecode(req.body) as Map).cast<String, dynamic>();
    final route = routes['${parts[2]}.${parts[3]}'];
    if (route == null) return http.Response('{"error":"nope"}', 404);
    return http.Response.bytes(
      utf8.encode(jsonEncode(route(body))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

Map<String, dynamic> _msg(String id, DateTime at, [String body = 'hi']) => {
  'id': id,
  'created_at': at.toUtc().toIso8601String(),
  'body': body,
  'sender_id': 'u',
};

Future<void> _settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late DatabaseFactory factory;
  late SembastBackend backend;
  late ReadCache cache;
  late _Node node;
  late TootiApiClient client;
  final t0 = DateTime.utc(2026, 12, 1, 10);

  setUp(() {
    factory = newDatabaseFactoryMemory();
    backend = SembastBackend(factory: factory, location: (n) => n);
    cache = ReadCache(backend);
    node = _Node();
    client = TootiApiClient(baseUrl: 'http://node', httpClient: node.client, cache: cache)..session = _session('alice');
  });

  test(
    'messenger messages are found on the device: every word, Persian and Arabic letters alike, never deleted ones',
    () async {
      Map<String, dynamic> m(String id, int ts, String body, {bool gone = false, String by = 'Dana'}) => {
        'id': id,
        'chat_id': 'c',
        'ts': ts,
        'body': body,
        'redacted': gone,
        'sender': {'name': by},
      };
      node.routes['messenger.history'] = (b) => {
        'messages': b['chat'] == 'c1'
            ? [m('1', 1, 'The Invoice is late'), m('2', 2, 'invoice', gone: true), m('3', 3, 'کتاب‌های علی')]
            : [m('4', 4, 'late invoice again')],
        'next': '',
      };
      await client.call('messenger', 'history', body: {'chat': 'c1', 'limit': 40});
      await client.call('messenger', 'history', body: {'chat': 'c2', 'limit': 40});
      await _settle();
      final before = node.calls;
      Future<List<String>> found(String q) async => [
        for (final (chat, j) in await cache.searchMessenger('alice', q)) '$chat/${j['id']}',
      ];
      expect(await found('late invoice'), ['c2/4', 'c1/1']);
      expect(await found('كتاب'), ['c1/3']);
      expect(await found('dana again'), ['c2/4']);
      expect(await found('nothing here'), isEmpty);
      expect(await found('  '), isEmpty);
      expect(await cache.searchMessenger('bob', 'invoice'), isEmpty);
      expect(node.calls, before);
    },
  );

  test('a read is answered from the cache when the node cannot be reached', () async {
    node.routes['users.dm_threads'] = (_) => {
      'threads': [
        {'peer': 'bob'},
      ],
    };
    final live = await client.call('users', 'dm_threads', body: {'limit': 50});
    expect(live.stale, isFalse);
    await _settle();
    node.offline = true;
    final kept = await client.call('users', 'dm_threads', body: {'limit': 50});
    expect(kept.stale, isTrue);
    expect((kept.body as Map)['threads'], hasLength(1));
    expect(cache.offline.value, isTrue);
    // A request that was never made has nothing to be answered with: the failure is not hidden.
    await expectLater(client.call('users', 'dm_threads', body: {'limit': 7}), throwsA(isA<ApiException>()));
  });

  test('peek shows the cached answer without asking the node (first paint)', () async {
    node.routes['spaces.space_list'] = (_) => {
      'spaces': [
        {'id': 's1'},
      ],
    };
    expect(await client.peek('spaces', 'space_list'), isNull);
    await client.call('spaces', 'space_list');
    await _settle();
    final calls = node.calls;
    final seen = await client.peek('spaces', 'space_list');
    expect((seen!.body as Map)['spaces'], hasLength(1));
    expect(node.calls, calls);
  });

  test('actions outside the policy and anonymous calls are never cached', () async {
    node.routes['users.call_poll'] = (_) => {'signal': 'secret'};
    node.routes['auth.config'] = (_) => {'signup': 'open'};
    await client.call('users', 'call_poll');
    final anon = TootiApiClient(baseUrl: 'http://node', httpClient: node.client, cache: cache);
    await anon.call('auth', 'config', anonymous: true);
    await _settle();
    node.offline = true;
    await expectLater(client.call('users', 'call_poll'), throwsA(isA<ApiException>()));
    await expectLater(client.call('auth', 'config', anonymous: true), throwsA(isA<ApiException>()));
  });

  group('conversation history', () {
    List<Map<String, dynamic>> history = [];
    setUp(() {
      node.routes['spaces.message_list'] = (body) {
        final before = body['before'] == null ? null : DateTime.parse(body['before'] as String);
        final limit = body['limit'] as int;
        final all = [
          for (final m in history)
            if (before == null || DateTime.parse(m['created_at'] as String).isBefore(before)) m,
        ];
        final page = all.length > limit ? all.sublist(all.length - limit) : all;
        return {
          'messages': page,
          'has_more': all.length > limit,
          'typing': ['x'],
          'can_send': true,
        };
      };
    });
    Future<Map<dynamic, dynamic>> read({DateTime? before, int limit = 3}) async =>
        (await client.call(
              'spaces',
              'message_list',
              body: {
                'space': 's',
                'room': 'r',
                'limit': limit,
                if (before != null) 'before': before.toUtc().toIso8601String(),
              },
            )).body
            as Map<dynamic, dynamic>;
    List<String> ids(Map<dynamic, dynamic> m) => [for (final x in m['messages'] as List) (x as Map)['id'] as String];

    test('the newest page and older pages are served offline, contiguous, with has_more', () async {
      history = [for (var i = 0; i < 8; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      final first = await read();
      expect(ids(first), ['m5', 'm6', 'm7']);
      await _settle();
      final older = await read(before: t0.add(const Duration(minutes: 5)));
      expect(ids(older), ['m2', 'm3', 'm4']);
      await _settle();
      node.offline = true;
      final newest = await read();
      expect(ids(newest), ['m5', 'm6', 'm7']);
      expect(newest['has_more'], isTrue);
      expect(newest['typing'], isNull, reason: 'who was typing is not a fact once offline');
      expect(ids(await read(before: t0.add(const Duration(minutes: 5)))), ['m2', 'm3', 'm4']);
      // Older than anything fetched: not invented.
      await expectLater(read(before: t0.add(const Duration(minutes: 2))), throwsA(isA<ApiException>()));
    });

    test('a page reaching the start marks the history complete', () async {
      history = [for (var i = 0; i < 3; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      final page = await read(limit: 10);
      expect(page['has_more'], isFalse);
      await _settle();
      node.offline = true;
      final kept = await read(limit: 10);
      expect(ids(kept), ['m0', 'm1', 'm2']);
      expect(kept['has_more'], isFalse);
    });

    test('a message deleted on the node disappears from the cache with the next read', () async {
      history = [for (var i = 0; i < 3; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      await read(limit: 10);
      history.removeAt(1);
      await read(limit: 10);
      await _settle();
      node.offline = true;
      expect(ids(await read(limit: 10)), ['m0', 'm2']);
    });

    test('an edit replaces the cached message', () async {
      history = [_msg('m0', t0, 'first')];
      await read();
      history = [_msg('m0', t0, 'edited')];
      await read();
      await _settle();
      node.offline = true;
      expect(((await read())['messages'] as List).single['body'], 'edited');
    });

    test('a page that does not touch what is cached replaces it (no false history across a gap)', () async {
      history = [for (var i = 0; i < 6; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      await read(limit: 2); // m4 m5
      await _settle();
      // Away for a long time: twenty more messages arrived, the page sees only the newest.
      history = [for (var i = 0; i < 40; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      await read(limit: 2); // m38 m39
      await _settle();
      node.offline = true;
      expect(ids(await read(limit: 5)), [
        'm38',
        'm39',
      ], reason: 'm4/m5 must not sit next to m38 as if nothing lay between');
    });

    test('only the newest messages of a long conversation are kept', () async {
      final small = ReadCache(
        SembastBackend(
          factory: newDatabaseFactoryMemory(),
          location: (n) => n,
          limits: const CacheLimits(messagesPerChat: 5),
        ),
      );
      final c = TootiApiClient(baseUrl: 'http://node', httpClient: node.client, cache: small)
        ..session = _session('alice');
      history = [for (var i = 0; i < 12; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      await c.call('spaces', 'message_list', body: {'space': 's', 'room': 'r', 'limit': 12});
      await _settle();
      node.offline = true;
      final kept =
          (await c.call('spaces', 'message_list', body: {'space': 's', 'room': 'r', 'limit': 50})).body
              as Map<dynamic, dynamic>;
      expect(ids(kept), ['m7', 'm8', 'm9', 'm10', 'm11']);
      expect(kept['has_more'], isTrue, reason: 'the start is no longer held');
    });

    test('deleting a message removes it from the cache at once', () async {
      history = [for (var i = 0; i < 3; i++) _msg('m$i', t0.add(Duration(minutes: i)))];
      await read(limit: 10);
      await _settle();
      node.routes['spaces.message_delete'] = (_) => {};
      await client.call('spaces', 'message_delete', body: {'space': 's', 'message': 'm1'});
      await _settle();
      node.offline = true;
      expect(ids(await read(limit: 10)), ['m0', 'm2']);
    });
  });

  test('a bridged chat pages offline through the tokens the node gave', () async {
    node.routes['messenger.history'] = (b) {
      if ('${b['before'] ?? ''}'.isEmpty) {
        return {
          'messages': [
            {'id': 'e3', 'ts': 3000, 'body': 'c'},
            {'id': 'e4', 'ts': 4000, 'body': 'd'},
          ],
          'next': 'tok1',
        };
      }
      return {
        'messages': [
          {'id': 'e1', 'ts': 1000, 'body': 'a'},
          {'id': 'e2', 'ts': 2000, 'body': 'b'},
        ],
        'next': '',
      };
    };
    await client.call('messenger', 'history', body: {'chat': 'c1', 'limit': 2});
    await _settle();
    await client.call('messenger', 'history', body: {'chat': 'c1', 'limit': 2, 'before': 'tok1'});
    await _settle();
    // A live message arrives while the chat is open.
    await cache.noteLiveMessenger('alice', 'c1', {'id': 'e5', 'ts': 5000, 'body': 'e'});
    await _settle();
    node.offline = true;
    final newest =
        (await client.call('messenger', 'history', body: {'chat': 'c1', 'limit': 3})).body as Map<dynamic, dynamic>;
    expect([for (final m in newest['messages'] as List) (m as Map)['id']], ['e3', 'e4', 'e5']);
    expect(newest['next'], 'tok1');
    final older =
        (await client.call('messenger', 'history', body: {'chat': 'c1', 'limit': 2, 'before': 'tok1'})).body
            as Map<dynamic, dynamic>;
    expect([for (final m in older['messages'] as List) (m as Map)['id']], ['e1', 'e2']);
    expect(older['next'], '');
    // A live message of a chat that was never read is not turned into a one-message history.
    await cache.noteLiveMessenger('alice', 'other', {'id': 'x', 'ts': 1});
    await expectLater(
      client.call('messenger', 'history', body: {'chat': 'other', 'limit': 2}),
      throwsA(isA<ApiException>()),
    );
  });

  group('accounts', () {
    test('another account never sees the first one\'s cache, and the first one\'s is deleted', () async {
      node.routes['users.dm_threads'] = (_) => {
        'threads': [
          {'peer': 'bob'},
        ],
      };
      await client.call('users', 'dm_threads');
      await _settle();
      expect(await client.peek('users', 'dm_threads'), isNotNull);

      client.session = _session('carol');
      await _settle();
      expect(await client.peek('users', 'dm_threads'), isNull);
      node.offline = true;
      await expectLater(client.call('users', 'dm_threads'), throwsA(isA<ApiException>()));
      expect(await backend.registry.load(), isNot(contains(SembastBackend.nameOf('alice'))));

      // Back to the first account: nothing of it is left on the device.
      client.session = _session('alice');
      await _settle();
      expect(await client.peek('users', 'dm_threads'), isNull);
    });

    test('a response that arrives after the account changed is not stored under the new one', () async {
      final gate = Completer<void>();
      final slow = MockClient((req) async {
        await gate.future;
        return http.Response(
          jsonEncode({
            'threads': [
              {'peer': 'bob'},
            ],
          }),
          200,
        );
      });
      final c = TootiApiClient(baseUrl: 'http://node', httpClient: slow, cache: cache)..session = _session('alice');
      final pending = c.call('users', 'dm_threads');
      c.session = _session('carol');
      gate.complete();
      await pending;
      await _settle();
      expect(await c.peek('users', 'dm_threads'), isNull, reason: 'alice\'s answer must not appear for carol');
      c.session = _session('alice');
      await _settle();
      expect(await c.peek('users', 'dm_threads'), isNull);
    });

    test('wipe (sign-out) deletes the account\'s cache and stops serving it', () async {
      node.routes['users.dm_threads'] = (_) => {'threads': <dynamic>[]};
      await client.call('users', 'dm_threads');
      await _settle();
      await cache.wipe('alice');
      expect(await client.peek('users', 'dm_threads'), isNull);
      // A late answer for the signed-out account is dropped, not written to a reopened database.
      await cache.store('alice', 'users', 'dm_threads', const {}, {'threads': <dynamic>[]});
      await _settle();
      expect(await backend.registry.load(), isEmpty);
    });

    test('signing in again after a sign-out starts empty', () async {
      node.routes['users.dm_threads'] = (_) => {
        'threads': [
          {'peer': 'bob'},
        ],
      };
      await client.call('users', 'dm_threads');
      await _settle();
      await cache.wipe('alice');
      client.session = null;
      client.session = _session('alice');
      await _settle();
      expect(await client.peek('users', 'dm_threads'), isNull);
      await client.call('users', 'dm_threads');
      await _settle();
      expect(await client.peek('users', 'dm_threads'), isNotNull);
    });
  });

  test('offline start: a fresh run of the app reads what the last one kept', () async {
    node.routes['users.dm_threads'] = (_) => {
      'threads': [
        {'peer': 'bob'},
      ],
    };
    node.routes['users.dm_list'] = (_) => {
      'messages': [_msg('m0', t0)],
      'has_more': false,
    };
    await client.call('users', 'dm_threads');
    await client.call('users', 'dm_list', body: {'peer': 'bob', 'limit': 50});
    await _settle();
    await cache.close();

    // "Restart": a new cache and client over the same storage, and no network at all.
    final cache2 = ReadCache(backend);
    node.offline = true;
    final c2 = TootiApiClient(
      baseUrl: 'http://node',
      httpClient: node.client,
      cache: cache2,
      session: _session('alice'),
    );
    expect(((await c2.peek('users', 'dm_threads'))!.body as Map)['threads'], hasLength(1));
    final chat = (await c2.peek('users', 'dm_list', body: {'peer': 'bob', 'limit': 50}))!.body as Map;
    expect(chat['messages'], hasLength(1));
    expect(chat['has_more'], isFalse);
  });

  test('the database on disk is encrypted and survives reopening with the key; a wrong key starts empty', () async {
    final dir = await Directory.systemTemp.createTemp('tooti_cache_test');
    addTearDown(() => dir.delete(recursive: true));
    final key = base64.decode(newCacheKey());
    SembastBackend make(List<int> k) => SembastBackend(
      factory: databaseFactoryIo,
      location: (n) => '${dir.path}/$n.db',
      codec: () => encryptedCacheCodec(k),
    );
    final b = make(key);
    final db = await b.open('alice');
    await db.putDoc('k', {'secret': 'PLAINTEXT-MARKER'});
    await db.close();
    final raw = File('${dir.path}/${SembastBackend.nameOf('alice')}.db').readAsStringSync();
    expect(raw.contains('PLAINTEXT-MARKER'), isFalse);
    expect(raw.contains('alice'), isFalse);

    final again = await make(key).open('alice');
    expect((await again.getDoc('k'))! as Map, {'secret': 'PLAINTEXT-MARKER'});
    await again.close();

    final wrong = await make(base64.decode(newCacheKey())).open('alice');
    expect(await wrong.getDoc('k'), isNull);
    await wrong.close();
  });

  test('docs are trimmed oldest first when over their budget', () async {
    final db = await SembastBackend(
      factory: newDatabaseFactoryMemory(),
      location: (n) => n,
      limits: const CacheLimits(docs: 40),
    ).open('a');
    for (var i = 0; i < 80; i++) {
      await db.putDoc('k$i', {'i': i});
    }
    expect(await db.getDoc('k0'), isNull);
    expect(await db.getDoc('k79'), isNotNull);
  });
}
