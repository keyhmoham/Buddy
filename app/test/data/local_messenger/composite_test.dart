import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tooti/src/core/live/live_connection.dart';
import 'package:tooti/src/core/network/api_client.dart';
import 'package:tooti/src/data/local_messenger/composite_messenger_api.dart';
import 'package:tooti/src/data/local_messenger/host_policy.dart';
import 'package:tooti/src/data/local_messenger/local_messenger_hub.dart';
import 'package:tooti/src/data/local_messenger/protocol.dart';
import 'package:tooti/src/data/services/node_messenger_api.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';

import 'engine_test.dart' show FakePlugin;
import 'host_test.dart' show FakeNet, MemKv;

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

const _src = 'Decillion.register({});';

void main() {
  late List<String> calls;
  late List<String> pluginLog;
  late CompositeMessengerApi api;
  late LocalMessengerHub hub;

  setUp(() async {
    calls = [];
    pluginLog = [];
    final client = TootiApiClient(
      baseUrl: 'https://node.test',
      httpClient: MockClient((req) async {
        final action = RegExp(r'/v1/messenger/([a-z_]+)$').firstMatch(req.url.path)!.group(1)!;
        final body = (jsonDecode(req.body) as Map).cast<String, dynamic>();
        calls.add('$action ${jsonEncode(body)}');
        switch (action) {
          case 'status':
            return json({'enabled': true});
          case 'platforms':
            return json({
              'platforms': [
                {
                  'id': 'bluesky',
                  'name': 'Bluesky',
                  'state': 'up',
                  'support': 'supported',
                  'flows': [
                    {'id': 'cloud', 'name': 'Cloud'},
                  ],
                  'logins': <dynamic>[],
                },
              ],
            });
          case 'chats':
            return json({
              'chats': [
                {'id': 'cloud-1', 'platform': 'bluesky', 'title': 'Cloud chat', 'kind': 'dm', 'activity_at': 5},
              ],
            });
          case 'history':
            return json({'messages': <dynamic>[], 'next': ''});
          case 'browser_handoff_start':
            return json({
              'session': 'S1',
              'ticket': 't',
              'path': '/v1/messenger/browser/S1',
              'process': 'H1',
              'status': {'state': 'waiting', 'w': 300, 'h': 500},
            });
          case 'browser_handoff':
            return json({
              'values': {'sid': 'VALUE'},
            });
          case 'local_rooms_sync':
            return json({'rooms': <dynamic>[]});
          case 'local_rooms':
            return json({'rooms': <dynamic>[]});
        }
        return json({'error': 'NOT_FOUND: no', 'code': 'NOT_FOUND'}, 404);
      }),
    );
    final node = NodeMessengerApi(client, LiveConnection.still());
    final bundle = PluginBundle(
      manifest: PluginManifest.fromJson({
        'id': 'bluesky',
        'network': 'bluesky',
        'name': 'Bluesky',
        'version': '1',
        'net': ['bsky.social'],
        'web': 'yes',
        'flows': [
          {'id': 'pw', 'name': 'Password'},
        ],
        'caps': <String, dynamic>{},
      }),
      source: _src,
      sha256: sha256Hex(_src),
    );
    hub = LocalMessengerHub(
      node,
      kv: MemKv(),
      net: FakeNet(),
      sandbox: (_) => FakePlugin(pluginLog),
      plugins: () async => [bundle],
    );
    api = CompositeMessengerApi(node, hub);
    // The hub is only on where a sandbox exists; the tests run on the VM, which has a stand-in.
  });

  test('without an engine the composite is the node', () async {
    expect(await api.available(), isTrue);
    expect((await api.platforms()).single.onDevice, isFalse);
    expect((await api.chats()).single.id, 'cloud-1');
  });

  test('once the engine runs, device networks join the node’s and local chats are routed to it', () async {
    if (!hub.supported) {
      // flutter test runs with an Android target but a VM without a headless web view: use the engine directly.
      markTestSkipped('sandbox not supported on this host');
      return;
    }
    await hub.setAccount('acct-1');
    final platforms = await api.platforms();
    expect(platforms.map((p) => p.onDevice), [false, true]);
    final s = await api.startLogin('bluesky', 'pw', local: true);
    expect(s.processId, startsWith('acct_'));
    final done = await api.loginStep(s.processId, 'creds', 'user_input', {'handle': 'alice'});
    expect(done.done, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final chats = await api.chats();
    expect(chats.map((c) => c.title), ['Cloud chat', 'Bob Private']);
    final local = chats.last.id;
    calls.clear();
    await api.history(local);
    await api.send(local, 'hi');
    expect(
      calls.where((c) => c.startsWith('history')),
      isEmpty,
      reason: 'a chat on this device never asks the node for its messages',
    );
    await api.history('cloud-1');
    expect(calls.single, startsWith('history'));
    // Searching in it reads it back here; the words go nowhere.
    calls.clear();
    final word = (await api.history(local)).messages.first.body.split(' ').first;
    expect((await api.searchChat(local, word.toUpperCase())).messages, isNotEmpty);
    expect((await api.searchChat(local, 'nothing like this')).messages, isEmpty);
    expect(calls, isEmpty);
    await expectLater(api.searchMembers(local, 'a'), throwsA(isA<GatewayException>()));
    await expectLater(api.startPoll(local, question: 'q', answers: ['a', 'b']), throwsA(isA<GatewayException>()));
    // Agent access, pin, mute and clear for a chat on this device are device-only settings.
    expect((await api.setAgentAccess(local, true)).agentAccess, isTrue);
    await api.setChatPrefs(local, pinned: true);
    final pinned = (await api.chats()).firstWhere((c) => c.id == local);
    expect(pinned.pinned, isTrue);
    expect(pinned.pinnedAt, isPositive);
    final cleared = (await api.clearChat(local)).chat;
    expect((cleared.cleared, cleared.last, cleared.unread, cleared.pinned), (true, null, 0, true));
    expect(
      calls.where((c) => c.contains('pin') || c.contains('agent')),
      isEmpty,
      reason: 'the node is not asked about a chat on this device',
    );
  });

  test(
    'a sign-in done in the node’s browser: the values come to this device once and go to the plugin, not to the node',
    () async {
      await hub.setAccount('acct-1');
      final s = await api.startLogin('bluesky', 'pw', local: true);
      final b = await api.browserStart(s.processId, width: 300, height: 500);
      expect(b.session, 'S1');
      expect(b.url, 'wss://node.test/v1/messenger/browser/S1?ticket=t');
      expect(
        calls.firstWhere((c) => c.startsWith('browser_handoff_start')),
        contains('"step_id":"creds"'),
        reason: 'the plugin’s own step goes to the node’s browser',
      );
      final done = await api.loginStep(s.processId, 'creds', 'cookies', const {}, browser: 'S1');
      expect(done.done, isTrue);
      expect(
        calls.where((c) => c.startsWith('login_step')),
        isEmpty,
        reason: 'a local login never goes through the node’s bridge',
      );
      expect(pluginLog.where((l) => l.startsWith('loginStep')).single, contains('"sid":"VALUE"'));
      // The session is single-use.
      await expectLater(
        api.loginStep(s.processId, 'creds', 'cookies', const {}, browser: 'S1'),
        throwsA(isA<GatewayException>()),
      );
    },
  );

  test('a paste on this device is a JSON object of the values; anything else is explained', () async {
    await hub.setAccount('acct-1');
    final s = await api.startLogin('bluesky', 'pw', local: true);
    await expectLater(
      api.loginStep(s.processId, 'creds', 'cookies', const {}, paste: "curl 'https://x' -H 'cookie: a=b'"),
      throwsA(isA<GatewayException>().having((e) => e.code, 'code', 'bad_input')),
    );
    expect((await api.loginStep(s.processId, 'creds', 'cookies', const {}, paste: '{"sid":"abc"}')).done, isTrue);
    expect(pluginLog.where((l) => l.startsWith('loginStep')).single, contains('"sid":"abc"'));
  });
}
