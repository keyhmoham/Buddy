import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/local_messenger/engine.dart';
import 'package:tooti/src/data/local_messenger/host_policy.dart';
import 'package:tooti/src/data/local_messenger/protocol.dart';
import 'package:tooti/src/data/local_messenger/room_sync.dart';
import 'package:tooti/src/domain/models/messenger.dart';

import 'host_test.dart' show FakeNet, MemKv;

/// Stands in for a plugin's sandbox: it speaks the RPC the real runtime speaks (`ready`, `req`/`res`, `ev`).
class FakePlugin implements Transport {
  FakePlugin(this.log, {this.sendReady = true}) {
    if (sendReady) scheduleMicrotask(() => _up({'k': 'ev', 'n': 'ready'}));
  }
  final List<String> log;
  final bool sendReady;
  void Function(String)? _l;
  void Function()? dead;
  bool closed = false;

  void _up(Map<String, Object?> m) => _l?.call(jsonEncode(m));

  /// A plugin-side event.
  void emit(String n, Object? d) => _up({'k': 'ev', 'n': n, 'd': d});

  @override
  void post(String message) {
    final m = jsonDecode(message) as Map;
    if (m['k'] != 'req') return;
    final p = (m['p'] as Map?) ?? {};
    log.add('${m['m']}:${jsonEncode(p)}');
    Object? v;
    switch (m['m']) {
      case 'loginStart':
        v = {
          'step_id': 'creds',
          'type': 'user_input',
          'fields': [
            {'id': 'handle', 'type': 'text', 'name': 'Handle'},
          ],
        };
      case 'loginStep':
        if (p['data'] is Map && (p['data'] as Map)['handle'] == 'bad') {
          v = {'bad_input': 'No such handle.'};
        } else {
          emit('session', {
            'session': {'token': 'SECRET-TOKEN'},
          });
          v = {'step_id': 'done', 'type': 'complete', 'login_id': 'alice@example.org'};
        }
      case 'connect':
        v = null;
      case 'chats':
        v = [
          {
            'id': 'native-1',
            'title': 'Bob Private',
            'kind': 'dm',
            'activity_at': 1700000000000,
            'unread': 2,
            'last': {
              'id': 'm1',
              'ts': 1700000000000,
              'kind': 'text',
              'body': 'hello',
              'sender': {'id': 'bob', 'name': 'Bob', 'me': false},
            },
          },
        ];
      case 'history':
        v = {
          'messages': [
            {
              'id': 'm1',
              'ts': 1700000000000,
              'kind': 'text',
              'body': 'hello',
              'sender': {'id': 'bob', 'name': 'Bob', 'me': false},
            },
          ],
          'next': '',
        };
      case 'send':
        v = {'event_id': 'e1'};
      default:
        v = null;
    }
    scheduleMicrotask(() => _up({'k': 'res', 'id': m['id'], 'ok': true, 'v': v}));
  }

  @override
  void onMessage(void Function(String) l) => _l = l;
  @override
  void onDead(void Function() l) => dead = l;
  @override
  void close() => closed = true;
}

const _src = 'Decillion.register({});';
PluginBundle bundle({String? badHash}) => PluginBundle(
  manifest: PluginManifest.fromJson({
    'id': 'bluesky',
    'network': 'bluesky',
    'name': 'Bluesky',
    'version': '1',
    'net': ['bsky.social'],
    'web': 'yes',
    'flows': [
      {'id': 'pw', 'name': 'Handle and password'},
    ],
    'caps': {'reply': true, 'delete': true, 'files': false},
  }),
  source: _src,
  sha256: badHash ?? sha256Hex(_src),
);

void main() {
  late MemKv kv;
  late List<String> log;
  late List<FakePlugin> plugins;
  late List<(List<RoomEntry>, List<String>)> synced;

  LocalMessengerEngine make({PluginBundle? b, bool sync = true}) => LocalMessengerEngine(
    EngineDeps(
      registry: [b ?? bundle()],
      runtime: 'RUNTIME',
      sandbox: (html) {
        expect(html, contains("connect-src 'none'"));
        final p = FakePlugin(log);
        plugins.add(p);
        return p;
      },
      net: FakeNet(),
      kv: kv,
      random: secureRandom,
      syncDelay: const Duration(milliseconds: 5),
      roomSync: sync
          ? (u, r) async {
              synced.add((u, r));
              return [for (final e in u) RoomLink(id: e.id, spaceId: 's', roomId: 'r', threadKey: e.id)];
            }
          : null,
    ),
  );

  setUp(() {
    kv = MemKv();
    log = [];
    plugins = [];
    synced = [];
  });

  Future<LocalMessengerEngine> signedIn() async {
    final e = make();
    await e.start();
    final s = await e.loginStart('bluesky', 'pw');
    expect(s.step.type, 'user_input');
    final done = await e.loginStep(s.step.processId, 'creds', 'user_input', {'handle': 'alice'}) as LocalStep;
    expect(done.step.done, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return e;
  }

  test(
    'login: steps come back in the bridge shape, a wrong input keeps the login, the session goes to secure storage only',
    () async {
      final e = make();
      await e.start();
      final s = await e.loginStart('bluesky', 'pw');
      expect(s.platform, 'bluesky');
      expect(s.step.processId, startsWith('acct_'));
      final bad = await e.loginStep(s.step.processId, 'creds', 'user_input', {'handle': 'bad'});
      expect(bad, isA<LocalBadInput>());
      final ok = await e.loginStep(s.step.processId, 'creds', 'user_input', {'handle': 'alice'}) as LocalStep;
      expect(ok.step.done, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final id = s.step.processId;
      expect(kv.map['lm.$id.session'], contains('SECRET-TOKEN'));
      expect(kv.map['lm.accounts'], contains('alice@example.org'));
      final p = e.platforms().single;
      expect(p.onDevice, isTrue);
      expect(p.logins.single.state, 'CONNECTED');
      expect(p.logins.single.name, 'alice@example.org');
      expect(
        log.where((l) => l.startsWith('connect:')).single,
        contains('SECRET-TOKEN'),
        reason: 'once signed in, the plugin is connected with the session it just handed over',
      );
    },
  );

  test('chats get opaque ids; messages and sends are routed with the network’s own chat id', () async {
    final e = await signedIn();
    final chats = e.chats();
    expect(chats.single.id, matches(RegExp(r'^lc_[0-9a-f]{32}$')));
    expect(chats.single.title, 'Bob Private');
    expect(chats.single.unread, 2);
    expect(chats.single.caps.reply, isTrue, reason: 'the manifest’s caps');
    final h = await e.history(chats.single.id);
    expect(h.messages.single.chatId, chats.single.id);
    expect(await e.send(chats.single.id, 'hi', replyTo: 'm1'), 'e1');
    expect(log.last, allOf(contains('"chat":"native-1"'), contains('"text":"hi"'), contains('"reply_to":"m1"')));
    await expectLater(
      e.sendMedia(chats.single.id, Uint8List(3), name: 'a.png', mime: 'image/png'),
      throwsA(isA<StateError>()),
      reason: 'this plugin takes no files',
    );
    await expectLater(e.history('lc_unknown'), throwsA(isA<StateError>()));
  });

  test('a live message moves the chat and reaches the listener', () async {
    final e = await signedIn();
    final id = e.chats().single.id;
    final seen = <GatewayEvent>[];
    e.events.listen(seen.add);
    plugins.last.emit('message', {
      'chat': 'native-1',
      'message': {
        'id': 'm2',
        'ts': 1700000009999,
        'kind': 'text',
        'body': 'yo',
        'sender': {'id': 'bob', 'name': 'Bob', 'me': false},
      },
    });
    await Future<void>.delayed(Duration.zero);
    expect(seen.single.type, 'message');
    expect(seen.single.chatId, id);
    expect(seen.single.message?.body, 'yo');
    expect(e.chats().single.last?.body, 'yo');
    expect(e.chats().single.activityAt, 1700000009999);
  });

  test('the node learns room entries only: opaque ids, sealed titles, no messages', () async {
    final e = await signedIn();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(synced, isNotEmpty);
    final wire = jsonEncode([
      for (final (u, _) in synced)
        for (final x in u) x.toJson(),
    ]);
    expect(wire, isNot(contains('Bob')));
    expect(wire, isNot(contains('hello')));
    expect(wire, isNot(contains('native-1')));
    expect(wire, isNot(contains('SECRET')));
    expect(e.agentRoom(e.chats().single.id).roomId, 'r');
  });

  test('prefs (pin, mute, clear) stay on the device and survive a restart', () async {
    final e = await signedIn();
    final id = e.chats().single.id;
    await e.setPrefs(id, pinned: true, muted: true);
    expect(e.chats().single.pinned, isTrue);
    await e.setPrefs(id, clear: true);
    expect((await e.history(id)).messages, isEmpty, reason: 'cleared: older than now');
    e.stop();
    final again = make();
    await again.start();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(again.chats().single.pinned, isTrue);
    expect(again.chats().single.id, id, reason: 'the device key is kept, so ids are stable');
    expect(
      log.where((l) => l.startsWith('connect:') && l.contains('SECRET-TOKEN')),
      isNotEmpty,
      reason: 'the stored session is handed to the plugin on start',
    );
  });

  test('logout wipes the account, its session, its chats and what the person set', () async {
    final e = await signedIn();
    final id = e.chats().single.id;
    await e.setPrefs(id, pinned: true);
    final acct = e.platforms().single.logins.single.id;
    final seen = <GatewayEvent>[];
    e.events.listen(seen.add);
    expect(await e.logout('bluesky', acct), 1);
    expect(kv.map.keys.where((k) => k.startsWith('lm.$acct')), isEmpty);
    expect(kv.map['lm.accounts'], '[]');
    expect(kv.map.containsKey('lm.prefs'), isFalse);
    expect(e.chats(), isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(seen.map((x) => x.type), contains('chat_remove'));
    expect(plugins.first.closed, isTrue);
  });

  test('a plugin whose source does not match its hash is refused, and starts nothing', () async {
    final e = make(b: bundle(badHash: 'deadbeef'));
    await e.start();
    await expectLater(
      e.loginStart('bluesky', 'pw'),
      throwsA(isA<StateError>().having((x) => x.message, 'message', contains('refused'))),
    );
    expect(plugins, isEmpty);
    await expectLater(
      e.loginStart('nothing', 'x'),
      throwsA(isA<StateError>().having((x) => x.message, 'message', contains('no on-device plugin'))),
    );
  });

  test('a cancelled login leaves nothing behind', () async {
    final e = make();
    await e.start();
    final s = await e.loginStart('bluesky', 'pw');
    await e.loginCancel(s.step.processId);
    expect(plugins.single.closed, isTrue);
    expect(kv.map.keys.where((k) => k.contains(s.step.processId)), isEmpty);
    await expectLater(e.loginStep(s.step.processId, 'creds', 'user_input', {}), throwsA(isA<StateError>()));
  });

  test('a plugin that never starts fails the login instead of hanging', () async {
    final e = LocalMessengerEngine(
      EngineDeps(
        registry: [bundle()],
        runtime: 'R',
        sandbox: (_) => FakePlugin(log, sendReady: false),
        net: FakeNet(),
        kv: kv,
        random: secureRandom,
        readyTimeout: const Duration(milliseconds: 30),
      ),
    );
    await e.start();
    await expectLater(
      e.loginStart('bluesky', 'pw'),
      throwsA(isA<StateError>().having((x) => x.message, 'message', contains('did not start'))),
    );
  });
}
