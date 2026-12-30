import 'dart:convert';
import 'dart:typed_data';

import 'package:buddy/src/core/live/live_connection.dart';
import 'package:buddy/src/core/live/live_event.dart';
import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/data/services/node_messenger_api.dart';
import 'package:buddy/src/domain/models/gateway_exception.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// What the node answers to a refused action: `{error: "CODE: words", code: "CODE"}`.
http.Response refused(int status, String code, String words) => json(status, {'error': '$code: $words', 'code': code});

/// One call the app made: `messenger.<action>` and its body.
typedef Call = ({String action, Map<String, dynamic> body});

/// A node client over a mock transport. [answer] gets each action and its body.
({NodeMessengerApi api, List<Call> calls, LiveConnection live}) node(
  Future<http.Response> Function(String action, Map<String, dynamic> body) answer, {
  Session? session,
}) {
  final calls = <Call>[];
  final client = BuddyApiClient(
    baseUrl: 'https://node.test',
    session: session,
    httpClient: MockClient((req) async {
      expect(req.method, 'POST');
      final m = RegExp(r'^/v1/messenger/([a-z_]+)$').firstMatch(req.url.path);
      expect(m, isNotNull, reason: 'every messenger call is one action of the node: ${req.url.path}');
      final body = (jsonDecode(req.body) as Map).cast<String, dynamic>();
      calls.add((action: m!.group(1)!, body: body));
      return answer(m.group(1)!, body);
    }),
  );
  final live = LiveConnection.still();
  return (api: NodeMessengerApi(client, live), calls: calls, live: live);
}

const _session = Session(
  accountId: '0000000000000001abcdefabcdefabcd',
  handle: 'ada',
  token: 'tok-1',
  privateKey: '',
  publicKey: '',
);

void main() {
  group('availability', () {
    test('a node with messengers on is available, anything else is simply not', () async {
      expect(
        await node(
          (a, b) async => json(200, {
            'enabled': true,
            'bridges': ['telegram'],
          }),
        ).api.available(),
        isTrue,
      );
      expect(
        await node(
          (a, b) async => json(200, {'enabled': false, 'reason': 'the node has no messenger host configured'}),
        ).api.available(),
        isFalse,
      );
      expect(await node((a, b) async => refused(404, 'NOT_FOUND', 'no such action')).api.available(), isFalse);
      expect(await node((a, b) async => throw http.ClientException('offline')).api.available(), isFalse);
      expect(await node((a, b) async => http.Response('<html>', 200)).api.available(), isFalse);
    });
  });

  group('the requests', () {
    test('each call is a signed action of the messenger namespace with the node\'s own field names', () async {
      final t = node(
        (a, b) async => json(200, {
          'event_id': r'$e1',
          'step': {'process_id': 'telegram.P', 'step_id': 's', 'type': 'complete'},
          'platform': 'telegram',
          'chat': {'id': 'c', 'platform': 'telegram', 'kind': 'dm', 'agent_access': true},
          'chat_id': 'c1',
          'messages': <Object>[],
          'next': '',
        }),
      );
      final gw = t.api;
      await gw.send('chat1', 'hello', replyTo: r'$r', txn: 'tx-1');
      await gw.loginStep('telegram.P', 'step.one', 'user_input', {'code': '123'});
      await gw.react('chat1', r'$e', '👍', on: true);
      await gw.react('chat1', r'$e', '👍', on: false);
      await gw.setAgentAccess('chat1', true);
      await gw.history('chat1', before: 'tok', limit: 20);
      await gw.startDm('whatsapp', 'L1', '+15551234567');
      await gw.logout('whatsapp', 'L1');
      await gw.markRead('chat1');
      await gw.setChatPrefs('chat1', pinned: true);
      await gw.setChatPrefs('chat1', muted: false);
      await gw.deleteMessage('chat1', r'$e');
      await gw.vote('chat1', r'$p', ['a']);
      await gw.syncPlatform('telegram');
      expect(
        [for (final c in t.calls) '${c.action} ${jsonEncode(c.body)}'],
        [
          r'send {"chat":"chat1","text":"hello","reply_to":"$r","txn":"tx-1"}',
          'login_step {"process":"telegram.P","step_id":"step.one","type":"user_input","data":{"code":"123"}}',
          r'react {"chat":"chat1","event":"$e","key":"👍","on":true}',
          r'react {"chat":"chat1","event":"$e","key":"👍","on":false}',
          'agent_access {"chat":"chat1","allow":true}',
          'history {"chat":"chat1","limit":20,"before":"tok"}',
          'chat_start {"platform":"whatsapp","identifier":"+15551234567","login":"L1"}',
          'logout {"platform":"whatsapp","login":"L1"}',
          'read {"chat":"chat1"}',
          'chat_pin {"chat":"chat1"}',
          'chat_unmute {"chat":"chat1"}',
          r'delete {"chat":"chat1","event":"$e"}',
          r'poll_vote {"chat":"chat1","poll":"$p","answers":["a"]}',
          'platform_sync {"platform":"telegram"}',
        ],
      );
    });

    test('a file goes as base64 with its size hints, a group as the node names its fields', () async {
      final t = node((a, b) async => json(200, {'event_id': 'm1', 'chat_id': 'g1', 'mxc': 'mxc://s/p'}));
      await t.api.sendMedia(
        'chat1',
        Uint8List.fromList([1, 2, 3]),
        name: 'a.ogg',
        mime: 'audio/ogg',
        voice: true,
        durationMs: 1500,
      );
      await t.api.uploadAvatar(Uint8List.fromList([9]), 'image/png');
      await t.api.createGroup(
        platform: 'telegram',
        login: '',
        type: 'group',
        name: 'Team',
        participants: const ['u1'],
        disappearMs: 0,
      );
      expect(t.calls[0].body, {
        'chat': 'chat1',
        'name': 'a.ogg',
        'mime': 'audio/ogg',
        'data': base64Encode([1, 2, 3]),
        'voice': true,
        'duration_ms': 1500,
      });
      expect(t.calls[1].body, {
        'mime': 'image/png',
        'data': base64Encode([9]),
      });
      expect(t.calls[2].action, 'group_create');
      expect(t.calls[2].body, {
        'platform': 'telegram',
        'type': 'group',
        'name': 'Team',
        'participants': ['u1'],
      });
    });

    test('a group page reads the node\'s group answer', () async {
      final t = node(
        (a, b) async => json(200, {
          'group': {
            'chat_id': 'g1',
            'name': 'Team',
            'members': [
              {'id': 'u1', 'name': 'Ann', 'role': 'admin', 'me': true},
            ],
          },
          'can': {'rename': true, 'kick': false},
          'manage': {'rename': true},
        }),
      );
      final g = await t.api.group('g1');
      expect(g.name, 'Team');
      expect(g.members.single.admin, isTrue);
      expect(g.can.rename, isTrue);
      expect(t.calls.single.action, 'group');
      expect(t.calls.single.body, {'chat': 'g1'});
    });
  });

  group('errors', () {
    test('the node\'s "CODE: words" is shown as its words, with a lower-case code', () async {
      final gw = node((a, b) async => refused(400, 'INVALID_ARGUMENT', 'That phone number is not valid')).api;
      await expectLater(
        gw.startLogin('telegram', 'phone'),
        throwsA(
          isA<GatewayException>()
              .having((e) => e.message, 'message', 'That phone number is not valid')
              .having((e) => e.code, 'code', 'invalid_argument')
              .having((e) => e.status, 'status', 400),
        ),
      );
    });

    test('a signed-out person and a node that cannot be reached are told apart', () async {
      await expectLater(
        node((a, b) async => refused(401, 'UNAUTHENTICATED', 'sign in')).api.chats(),
        throwsA(isA<GatewayException>().having((e) => e.isExpiredSession, 'expired', isTrue)),
      );
      await expectLater(
        node((a, b) async => throw http.ClientException('offline')).api.chats(),
        throwsA(isA<GatewayException>().having((e) => e.isUnavailable, 'unavailable', isTrue)),
      );
    });
  });

  group('media', () {
    test('a chat\'s own picture is a Decillion file already; the session rides in the address', () async {
      final t = node((a, b) async => json(200, {}), session: _session);
      final chat = BridgedChat.fromJson({
        'id': 'c',
        'platform': 'whatsapp',
        'kind': 'dm',
        'avatar': 'media/tok',
        'avatar_file': 'f1',
      });
      expect(chat.avatar, 'file/f1', reason: 'the stored picture wins over the bridge\'s token');
      expect(t.api.mediaUrl(chat.avatar), 'https://node.test/v1/files/f1/content?token=tok-1');
      expect(t.calls, isEmpty, reason: 'nothing is asked of the node for it');
    });

    test(
      'a message\'s media is streamed by the node: an address with the session, nothing is opened or stored',
      () async {
        final t = node((a, b) async => json(200, {}), session: _session);
        expect(t.api.mediaUrl('media/abc'), 'https://node.test/v1/messenger/media/abc?token=tok-1');
        expect(t.api.mediaUrl('media/abc', chat: 'chat1'), 'https://node.test/v1/messenger/media/abc?token=tok-1');
        expect(t.calls, isEmpty, reason: 'the node is asked nothing until the picture loads');
        expect(t.api.mediaUrl(''), isNull);
      },
    );
  });

  group('live changes', () {
    Map<String, dynamic> news(String from, String cursor, List<Map<String, dynamic>> events) => {
      'from': from,
      'cursor': cursor,
      'events': events,
    };
    final snapshot = {
      'cursor': 'e:1',
      'reset': true,
      'chats': [
        {'id': 'c1', 'platform': 'telegram', 'title': 'Dana', 'kind': 'dm'},
      ],
      'events': <Object>[],
    };

    test('one request answers the chats; what changes comes on the live connection and asks nothing', () async {
      final t = node((a, b) async => json(200, snapshot));
      final got = <GatewayEvent>[];
      final heard = t.api.events().listen(got.add);
      addTearDown(heard.cancel);
      await pumpEventQueue();
      expect(got.single.type, 'snapshot');
      expect(got.single.snapshot?.single.title, 'Dana');

      t.live
        ..deliver(
          LiveEvent(
            'messenger',
            data: news('e:1', 'e:2', [
              {
                'type': 'message',
                'chat_id': 'c1',
                'message': {
                  'id': 'm',
                  'chat_id': 'c1',
                  'ts': 5,
                  'body': 'x',
                  'sender': {'me': true},
                  'plugin': {
                    'body': {'type': 'Text'},
                  },
                },
              },
            ]),
          ),
        )
        ..deliver(
          LiveEvent(
            'messenger',
            data: news('e:2', 'e:4', [
              {'type': 'chat_remove', 'chat_id': 'c1'},
              {
                'type': 'typing',
                'chat_id': 'c2',
                'typing': ['Ann'],
              },
            ]),
          ),
        );
      await pumpEventQueue();
      expect(got.map((e) => e.type), ['snapshot', 'message', 'chat_remove', 'typing']);
      expect(got[1].message?.plugin, {
        'body': {'type': 'Text'},
      }, reason: 'what the node\'s plugins drew rides with the message');
      expect(got[2].chatId, 'c1');
      expect(got[3].typing, ['Ann']);
      expect(t.calls, hasLength(1));
      expect(t.calls.single.body.containsKey('cursor'), isFalse);
    });

    test('news that does not go on from here is read once, from where the app is', () async {
      final t = node(
        (a, b) async => b.containsKey('cursor')
            ? json(200, {
                'cursor': 'e:3',
                'events': [
                  {
                    'type': 'typing',
                    'chat_id': 'c1',
                    'typing': ['Ann'],
                  },
                  {'type': 'typing', 'chat_id': 'c1', 'typing': <String>[]},
                ],
              })
            : json(200, snapshot),
      );
      final got = <GatewayEvent>[];
      final heard = t.api.events().listen(got.add);
      await pumpEventQueue();
      t.live.deliver(
        LiveEvent(
          'messenger',
          data: news('e:2', 'e:3', [
            {'type': 'typing', 'chat_id': 'c1', 'typing': <String>[]},
          ]),
        ),
      );
      await pumpEventQueue();
      expect(t.calls.map((c) => c.body['cursor']), [null, 'e:1']);
      expect(got.map((e) => e.typing.length), [0, 1, 0], reason: 'each event once');

      await heard.cancel();
      t.live.deliver(LiveEvent.everything);
      await pumpEventQueue();
      expect(t.calls, hasLength(2), reason: 'nobody follows any more');
    });

    test('a failed read ends the stream with the error, so the repository reconnects', () async {
      final t = node((a, b) async => refused(503, 'UNAVAILABLE', 'your chats are still loading'));
      await expectLater(t.api.events().first, throwsA(isA<GatewayException>().having((e) => e.status, 'status', 503)));
    });
  });

  group('bots', () {
    test('a button press and a single chat read are the node\'s button_press and chat actions', () async {
      final t = node(
        (a, b) async => a == 'chat'
            ? json(200, {
                'chat': {
                  'id': 'chat1',
                  'platform': 'telegram',
                  'kind': 'dm',
                  'bot': {
                    'commands': [
                      {'command': 'start', 'description': 'Begin'},
                    ],
                  },
                },
              })
            : json(200, {'text': 'Saved', 'alert': true, 'url': 'https://app.example', 'web_app': true}),
      );
      final r = await t.api.pressButton('chat1', r'$m', 'i0.1');
      expect((r.text, r.alert, r.url, r.webApp), ('Saved', true, 'https://app.example', true));
      expect(t.calls.first.action, 'button_press');
      expect(t.calls.first.body, {'chat': 'chat1', 'message': r'$m', 'button': 'i0.1'});
      final c = await t.api.chat('chat1');
      expect(c!.bot!.commands.single.command, 'start');
    });
  });

  group('plugins run on the node', () {
    test('a tap is asked of the node and answered with its actions as they are', () async {
      final t = node(
        (a, b) async => json(200, {
          'actions': [
            {
              'type': 'vote',
              'poll': r'$p',
              'answers': ['a'],
            },
          ],
          'entries': [
            {
              'id': 'poll',
              'label': 'Poll',
              'icon': 'poll',
              'action': {'type': 'dialog', 'kind': 'poll'},
            },
          ],
        }),
      );
      final raw = await t.api.pluginAction('chat1', r'$m', 'vote', {
        'answers': ['a'],
      });
      expect((raw as Map)['actions'], hasLength(1));
      expect(t.calls.first.action, 'plugin_action');
      expect(t.calls.first.body, {
        'chat': 'chat1',
        'message': r'$m',
        'handler': 'vote',
        'data': {
          'answers': ['a'],
        },
      });
      expect(await t.api.composerEntries('chat1'), isA<List<Object?>>());
    });

    test('the node lists its plugins (their code is not the app\'s business)', () async {
      final t = node(
        (a, b) async => json(200, {
          'plugins': [
            {
              'id': 'generic',
              'name': 'Generic',
              'version': '1',
              'networks': ['*'],
              'hooks': ['renderMessage'],
              'capabilities': ['messenger.render'],
              'hash': 'h',
            },
          ],
        }),
      );
      final list = await t.api.plugins();
      expect(list.single.drawsFor('whatsapp'), isTrue);
    });
  });

  test('models read the unified shapes, tolerating what is missing', () {
    final p = MessengerPlatform.fromJson({
      'id': 'telegram',
      'name': 'Telegram',
      'state': 'up',
      'support': 'supported',
      'start_chat': {'supported': true, 'kind': 'username', 'hint': '@username'},
      'flows': [
        {'id': 'phone', 'name': 'Phone Number'},
      ],
      'logins': [
        {'id': 'L1', 'name': 'Ann', 'state': 'CONNECTED'},
      ],
    });
    expect(p.isUp && p.canLogin, isTrue);
    expect(p.logins.single.platform, 'telegram');
    expect(p.logins.single.connected, isTrue);
    expect(MessengerPlatform.fromJson({'id': 'x'}).flows, isEmpty);

    final step = LoginStep.fromJson({
      'process_id': 'telegram.P',
      'step_id': 's',
      'type': 'user_input',
      'instructions': 'hi',
      'fields': [
        {
          'id': 'f',
          'type': 'select',
          'name': 'Pick',
          'options': [
            {'id': 'a', 'name': 'A'},
          ],
        },
      ],
    }, platform: 'telegram');
    expect(step.fields.single.options.single.id, 'a');
    final qr = LoginStep.fromJson({
      'process_id': 'p',
      'step_id': 's',
      'type': 'display_and_wait',
      'display': {'kind': 'qr', 'data': '2@abc'},
    });
    expect(qr.display?.kind, 'qr');
    expect(LoginStep.fromJson({'type': 'complete', 'login_id': 'L9'}).done, isTrue);

    final snap = GatewayEvent.parse('snapshot', {
      'chats': [
        {'id': 'c1', 'platform': 'telegram', 'title': 'Dana', 'kind': 'dm'},
      ],
    });
    expect(snap.snapshot?.single.title, 'Dana');
    final ev = GatewayEvent.parse('message', {
      'type': 'message',
      'chat_id': 'c1',
      'message': {
        'id': 'm',
        'chat_id': 'c1',
        'ts': 5,
        'body': 'x',
        'sender': {'me': true},
      },
    });
    expect(ev.message?.sender.me, isTrue);
    expect(ev.message?.plugin, isNull);
    final prefs = GatewayEvent.parse('', {
      'type': 'chat_prefs',
      'chat_id': 'c1',
      'prefs': {'pinned': true, 'pinned_at': 7},
    });
    expect((prefs.type, prefs.chatId), ('chat_prefs', 'c1'));
    expect(prefs.prefs, (pinned: true, pinnedAt: 7, muted: false));
    final c = BridgedChat.fromJson({
      'id': 'c',
      'platform': 'x',
      'kind': 'dm',
      'pinned': true,
      'muted': true,
      'thread_key': 'messenger:x:c',
    });
    expect(c.title, 'Chat');
    expect(c.pinned && c.muted, isTrue);
    expect(MessengerLogin.fromJson({'id': 'L', 'state': 'BAD_CREDENTIALS'}).needsAttention, isTrue);
  });

  group('a login step that takes a person\'s time', () {
    const stepJson = {
      'platform': 'whatsapp',
      'step': {'process_id': 'whatsapp.p1', 'step_id': 'code', 'type': 'complete'},
    };

    test('"pending" answers are asked again until the step is done', () async {
      var asked = 0;
      final gw = node((a, b) async {
        asked++;
        return asked < 4 ? json(200, {'pending': true}) : json(200, stepJson);
      }).api;
      final step = await gw.loginStep('whatsapp.p1', 'code', 'display_and_wait', const {});
      expect(step.type, 'complete');
      expect(asked, 4);
    });

    test('a call lost on the way (a browser in the background) is made again, not shown as a failure', () async {
      var asked = 0;
      final gw = node((a, b) async {
        asked++;
        if (asked <= 2) throw http.ClientException('Failed to fetch');
        return json(200, stepJson);
      }).api;
      final step = await gw.loginStep('whatsapp.p1', 'code', 'display_and_wait', const {});
      expect(step.type, 'complete');
      expect(asked, 3);
    });

    test('a refusal from the network is not repeated: it is the answer', () async {
      var asked = 0;
      final gw = node((a, b) async {
        asked++;
        return refused(400, 'INVALID_ARGUMENT', 'Entering code or scanning QR timed out.');
      }).api;
      await expectLater(
        gw.loginStep('whatsapp.p1', 'code', 'display_and_wait', const {}),
        throwsA(isA<GatewayException>().having((e) => e.message, 'message', contains('timed out'))),
      );
      expect(asked, 1);
    });

    test('leaving the login stops the waiting calls', () async {
      var asked = 0;
      late NodeMessengerApi gw;
      gw = node((a, b) async {
        if (a == 'login_cancel') return json(200, {'ok': true});
        asked++;
        if (asked == 2) await gw.cancelLogin('whatsapp.p1');
        return json(200, {'pending': true});
      }).api;
      await expectLater(
        gw.loginStep('whatsapp.p1', 'code', 'display_and_wait', const {}),
        throwsA(isA<GatewayException>().having((e) => e.code, 'code', 'cancelled')),
      );
      expect(asked, 2);
    });

    test('pasted cookies are sent as paste', () async {
      final t = node((a, b) async => json(200, stepJson));
      await t.api.loginStep('gmessages.p', 'google', 'cookies', const {}, paste: "curl 'https://x'");
      expect(t.calls.single.body['paste'], "curl 'https://x'");
      expect(t.calls.single.body['type'], 'cookies');
    });

    test('a paste that cannot be read is an answer of the node, shown as a problem with what was pasted', () async {
      final gw = node(
        (a, b) async => json(200, {'bad_input': 'that is not a cURL command, a JSON object or a Cookie header'}),
      ).api;
      await expectLater(
        gw.loginStep('gmessages.p', 'google', 'cookies', const {}, paste: 'nonsense'),
        throwsA(
          isA<GatewayException>()
              .having((e) => e.code, 'code', 'bad_input')
              .having((e) => e.message, 'message', contains('cURL')),
        ),
      );
    });
  });
}
