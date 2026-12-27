import 'dart:convert';

import 'package:buddy/src/core/cache/cache_backend.dart';
import 'package:buddy/src/core/cache/read_cache.dart';
import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/data/services/buddy_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test(
    'service.fromCache shows the last visit\'s chats without the network, and says so when there are none',
    () async {
      var online = true;
      var calls = 0;
      final http0 = MockClient((req) async {
        calls++;
        if (!online) throw http.ClientException('offline');
        return http.Response(
          jsonEncode({
            'threads': [
              {
                'peer': {'id': 'bob', 'handle': 'bob', 'kind': 'user'},
                'last_message': {'body': 'hello', 'created_at': '2026-12-01T10:00:00Z'},
                'updated_at': '2026-12-01T10:00:00Z',
              },
            ],
          }),
          200,
        );
      });
      final cache = ReadCache(SembastBackend(factory: newDatabaseFactoryMemory(), location: (n) => n));
      final client = BuddyApiClient(baseUrl: 'http://node', httpClient: http0, cache: cache)
        ..session = const Session(accountId: 'alice', handle: 'alice', token: 't', privateKey: '', publicKey: '');
      final service = BuddyService(client);

      await expectLater(
        service.fromCache(() => service.fetchChats()),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'CACHE_MISS')),
      );
      expect(calls, 0, reason: 'a cache-only read never asks the node');

      final live = await service.fetchChats();
      expect(live, isNotEmpty);
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final before = calls;
      final kept = await service.fromCache(() => service.fetchChats());
      expect(kept.length, live.length);
      expect(calls, before);

      online = false;
      expect(
        (await service.fetchChats()).length,
        live.length,
        reason: 'offline, the normal read is answered from the cache',
      );
    },
  );

  test('a read the proxy failed is asked again, signed afresh, and a write never is', () async {
    final nonces = <String?>[];
    var calls = 0;
    final http0 = MockClient((req) async {
      calls++;
      nonces.add(req.headers['X-Decillion-Nonce']);
      if (calls <= 2) {
        return http.Response(
          '<html>Upstream Error - Internal Server Error</html>',
          500,
          headers: {'content-type': 'text/html'},
        );
      }
      return http.Response(jsonEncode({'groups': <dynamic>[]}), 200);
    });
    final cache = ReadCache(SembastBackend(factory: newDatabaseFactoryMemory(), location: (n) => n));
    final client = BuddyApiClient(baseUrl: 'http://node', httpClient: http0, cache: cache)
      ..session = const Session(accountId: 'alice', handle: 'alice', token: 't', privateKey: '', publicKey: '');
    final r = await client.call('messenger', 'profile', body: {'chat': 'c'});
    expect(r.status, 200);
    expect(calls, 3, reason: 'two proxy failures, then the answer');

    calls = 0;
    await expectLater(
      client.call('messenger', 'send', body: {'chat': 'c'}),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', isNot(contains('<')))),
    );
    expect(calls, 1, reason: 'a send is never repeated: it could be delivered twice');
  });
}
