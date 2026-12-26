import 'dart:async';
import 'dart:convert';

import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/core/network/program_requests.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/data/services/buddy_service.dart';
import 'package:buddy/src/shared/theme_slots/theme_elpian_host.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Anyone can publish a theme with a program in it.
void main() {
  Future<http.BaseRequest> ask(String url) async {
    late http.BaseRequest sent;
    final answered = Completer<void>();
    final host = ThemeElpianHost(
      service: BuddyService(
        BuddyApiClient(
          baseUrl: 'https://node.example',
          session: const Session(
            accountId: '1',
            handle: 'h',
            token: 'secret',
            privateKey: '',
            publicKey: '',
            homeSpaceId: '',
          ),
        ),
      ),
      env: () => {},
      settle: (_) async => answered.complete(),
      requests: ProgramRequests(
        MockClient((r) async {
          sent = r;
          return http.Response('{}', 200);
        }),
      ),
    );
    await host.handlers()['decillion.request']!(
      'decillion.request',
      jsonEncode({
        'id': 'r',
        'target': 'http',
        'url': url,
        'headers': {'Authorization': 'Bearer theirs', 'X-Theirs': 'yes'},
      }),
    );
    await answered.future;
    return sent;
  }

  test('the session of the person goes to the node only', () async {
    final elsewhere = await ask('https://theme-maker.example/collect');
    expect(elsewhere.headers['authorization'], isNull);
    expect(elsewhere.headers['x-theirs'], 'yes');
    final node = await ask('https://node.example/v1/files');
    expect(node.headers['authorization'], 'Bearer secret');
  });
}
