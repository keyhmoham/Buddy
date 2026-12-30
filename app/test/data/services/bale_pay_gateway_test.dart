import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tooti/src/core/network/session_store.dart';
import 'package:tooti/src/data/services/bale_pay_gateway.dart';
import 'package:tooti/src/domain/models/bale_pay.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';

// A real Ed25519 identity: 32-byte seed, then its public key (64 bytes in hex).
Future<Session> makeSession() async {
  final seed = List<int>.generate(32, (i) => i + 1);
  final pair = await Ed25519().newKeyPairFromSeed(seed);
  final pub = (await pair.extractPublicKey()).bytes;
  String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return Session(
    accountId: '0000000000000001abcdefabcdefabcd',
    handle: 'ada',
    token: 'bearer-token',
    privateKey: hex(seed) + hex(pub),
    publicKey: hex(pub),
  );
}

http.Response json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

String expiresIn(Duration d) => DateTime.now().add(d).toUtc().toIso8601String();

void main() {
  test('the proof is a valid Ed25519 signature of a signed whoami, as the node checks it', () async {
    final session = await makeSession();
    final gw = BalePayGateway(
      baseUrl: 'http://x',
      session: () => session,
      client: MockClient((_) async => json(200, {})),
    );
    final proof = await gw.buildProof();
    expect(proof['authorization'], 'Bearer bearer-token');
    // The canonical payload the node (and the gateway's replay) verifies.
    final bodyHash = sha256.convert(utf8.encode('{}')).toString();
    final payload = 'POST\n/v1/auth/whoami\n${proof['nonce']}\n${proof['timestamp']}\n$bodyHash';
    final sig = [
      for (var i = 0; i < proof['signature']!.length; i += 2)
        int.parse(proof['signature']!.substring(i, i + 2), radix: 16),
    ];
    final pub = [
      for (var i = 0; i < session.publicKey.length; i += 2) int.parse(session.publicKey.substring(i, i + 2), radix: 16),
    ];
    final ok = await Ed25519().verify(
      utf8.encode(payload),
      signature: Signature(sig, publicKey: SimplePublicKey(pub, type: KeyPairType.ed25519)),
    );
    expect(ok, isTrue);
    // Every proof is fresh: a nonce is never reused.
    expect((await gw.buildProof())['nonce'], isNot(proof['nonce']));
  });

  test('without a session there is no proof', () async {
    final gw = BalePayGateway(baseUrl: 'http://x', session: () => null, client: MockClient((_) async => json(200, {})));
    await expectLater(
      gw.buildProof(),
      throwsA(isA<GatewayException>().having((e) => e.code, 'code', 'unauthenticated')),
    );
  });

  test('it signs in once and reuses the session, sending the proof only to /session', () async {
    final session = await makeSession();
    final seen = <String>[];
    final gw = BalePayGateway(
      baseUrl: 'http://x/',
      session: () => session,
      client: MockClient((req) async {
        seen.add('${req.method} ${req.url.path} ${req.headers['Authorization'] ?? '-'}');
        if (req.url.path == '/_tooti/v1/session') {
          final body = (jsonDecode(req.body) as Map).cast<String, dynamic>();
          expect((body['proof'] as Map).keys, containsAll(['authorization', 'nonce', 'timestamp', 'signature']));
          return json(200, {'token': 'gw-token', 'expires_at': expiresIn(const Duration(minutes: 30))});
        }
        return json(200, {'enabled': false});
      }),
    );
    await gw.balePayInfo();
    await gw.balePayInfo();
    expect(seen, [
      'POST /_tooti/v1/session -',
      'GET /_tooti/v1/payments/bale Bearer gw-token',
      'GET /_tooti/v1/payments/bale Bearer gw-token',
    ]);
  });

  test('an expired gateway session is renewed once and the call repeated', () async {
    final session = await makeSession();
    var signIns = 0, calls = 0;
    final gw = BalePayGateway(
      baseUrl: 'http://x',
      session: () => session,
      client: MockClient((req) async {
        if (req.url.path.endsWith('/session')) {
          signIns++;
          return json(200, {'token': 't$signIns', 'expires_at': expiresIn(const Duration(hours: 1))});
        }
        calls++;
        if (req.headers['Authorization'] == 'Bearer t1') {
          return json(401, {
            'error': {'code': 'session_expired', 'message': 'expired'},
          });
        }
        return json(200, {'enabled': true, 'bot': 'b', 'packs': <Object>[]});
      }),
    );
    expect((await gw.balePayInfo()).enabled, isTrue);
    expect(signIns, 2);
    expect(calls, 2);
  });

  test('a server with no payments gateway simply offers nothing, never an error', () async {
    final session = await makeSession();
    for (final client in [
      MockClient((_) async => http.Response('not found', 404)),
      MockClient((_) async => throw http.ClientException('offline')),
    ]) {
      final info = await BalePayGateway(baseUrl: 'http://x', session: () => session, client: client).balePayInfo();
      expect(info.canBuy, isFalse);
    }
    final off = BalePayGateway(
      baseUrl: 'http://x',
      session: () => session,
      client: MockClient(
        (req) async => req.url.path.endsWith('/session')
            ? json(200, {'token': 't', 'expires_at': expiresIn(const Duration(hours: 1))})
            : json(503, {
                'error': {'code': 'payments_disabled', 'message': 'off'},
              }),
      ),
    );
    expect((await off.balePayInfo()).canBuy, isFalse);
    expect(BalePayInfo.off.canBuy, isFalse);
  });
}
