import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/live/live_connection.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/core/network/api_client.dart';
import 'package:tooti/src/data/providers.dart';
import 'package:tooti/src/data/services/tooti_service.dart';
import 'package:tooti/src/features/messengers/data/drafts.dart';

import '../fake_tooti_service.dart';
import '../support/test_app.dart';

/// Takes its time to say who administers it.
class _Slow extends FakeTootiService {
  final role = Completer<bool>();
  @override
  Future<bool> fetchIsAdmin() => role.future;
  @override
  Future<String> fetchMyAvatar() async => 'picture';
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  test('a role that arrives after the sign-out is nobody\'s', () async {
    final node = _Slow(), app = TestApp(node);
    await pumpEventQueue();
    app.signIn();
    await app.read(sessionProvider.notifier).logout();
    node.role.complete(true);
    await pumpEventQueue();
    expect(app.read(sessionProvider).isAdmin, isFalse);
    expect(app.read(sessionProvider).avatar, isEmpty);
  });

  test('what was typed and not sent goes with the sign-out', () async {
    final app = TestApp(FakeTootiService());
    await pumpEventQueue();
    app.signIn();
    app.read(draftsProvider)['chat'] = 'half a thought';
    expect(app.read(draftsProvider), isNotEmpty);
    await app.read(sessionProvider.notifier).logout();
    expect(app.read(draftsProvider), isEmpty);
  });

  testWidgets('many changes in a row are read together', (tester) async {
    var reads = 0;
    final list = FutureProvider<int>((ref) async {
      ref.follow(const {'files'});
      return ++reads;
    });
    final app = TestApp(FakeTootiService());
    app.container.listen(list, (_, _) {});
    await tester.pump();
    expect(reads, 1);
    for (var i = 0; i < 20; i++) {
      app.live.deliver(const LiveEvent('files'));
      await tester.pump(const Duration(milliseconds: 5));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 2);
    app.container.dispose();
  });

  test('the live line hears of a request that did not reach the node', () async {
    var answer = http.Response('{}', 200);
    final client = TootiApiClient(baseUrl: 'https://node.example', httpClient: MockClient((_) async => answer));
    var missed = 0;
    client.onUnreached = () => missed++;
    final service = TootiService(client);
    Future<void> ask() => service.invokeAction('users', 'notifications_list').then((_) {}, onError: (_) {});

    await ask();
    answer = http.Response('{"code":"PERMISSION_DENIED","error":"no"}', 403);
    await ask();
    answer = http.Response('{"code":"UNAVAILABLE","error":"not here"}', 503);
    await ask();
    expect(missed, 0, reason: 'the node itself answered');
    answer = http.Response('<html>502 Bad Gateway</html>', 502);
    await ask();
    expect(missed, 1);
  });

  test('the app connects the two', () {
    final client = TootiApiClient(
      baseUrl: 'https://node.example',
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    final c = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(client), accountIdProvider.overrideWithValue('')],
    );
    final LiveConnection live = c.read(liveProvider);
    expect(client.onUnreached, live.missed);
    c.dispose();
    expect(client.onUnreached, isNull);
  });
}
