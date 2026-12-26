import 'dart:convert';

import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/data/repositories/agent_overlay_repository.dart';
import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/data/services/session_controller.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/data/repositories/market_repository.dart';
import 'package:buddy/src/data/services/buddy_service.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/data/repositories/room_repository.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:buddy/src/features/desk/presentation/free_desk.dart';
import 'package:buddy/src/features/desk/presentation/desk_layout_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fakes.dart';

/// A node keeping desks per (space, room), answering spaces.desktop_get / desktop_update.
class _Node {
  final desks = <String, List<Map<String, dynamic>>>{};
  final versions = <String, int>{};
  final calls = <String>[];

  Future<http.Response> handle(http.Request r) async {
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final action = r.url.pathSegments.last;
    if (action == 'agent_open') {
      return http.Response(jsonEncode({'space_id': 'twin-space', 'room_id': 'twin-room'}), 200, headers: {'content-type': 'application/json'});
    }
    if (action == 'service_thread') return http.Response(jsonEncode({'code': 'NOT_FOUND', 'error': 'thread'}), 404);
    final key = '${body['space']}/${body['room']}';
    final items = desks.putIfAbsent(key, () => []);
    if (r.url.path.endsWith('desktop_update')) {
      for (final op in (body['ops'] as List).cast<Map<String, dynamic>>()) {
        if (op['op'] == 'item_add') items.add({...(op['item'] as Map<String, dynamic>), 'id': op['id']});
      }
      versions[key] = (versions[key] ?? 1) + 1;
    }
    calls.add('${r.url.pathSegments.last} $key');
    if (!r.url.path.contains('desktop_')) return http.Response('{}', 200, headers: {'content-type': 'application/json'});
    final desk = {'version': versions[key] ?? 1, 'viewport': {'w': 900, 'h': 700}, 'windows': <Object>[], 'pins': <Object>[], 'items': items};
    return http.Response(jsonEncode({'desktop': desk, 'ids': <String>[]}), 200, headers: {'content-type': 'application/json'});
  }
}

AppDependencies _deps(_Node node, FakeMessengerApi api) {
  final service = BuddyService(BuddyApiClient(baseUrl: 'http://node', httpClient: MockClient(node.handle)));
  final d = AppDependencies(
    sessionController: SessionController(service),
    service: service,
    marketRepository: MarketRepository(service),
    roomRepository: RoomRepository(service),
    messengerApi: api,
    messengers: MessengerRepository(api, pollEvery: const Duration(hours: 1), messagePollEvery: const Duration(hours: 1)),
    agentApi: DecillionAgentApi(service),
  );
  d.sessionController.setSession(const Session(accountId: '00000000000000010000000000000001', handle: 'test', token: 'x', privateKey: '', publicKey: '', homeSpaceId: 'home'));
  return d;
}

void main() {
  testWidgets('a stroke drawn on a messenger chat\'s whiteboard stays (the twin room opens through the real node API)', (tester) async {
    tester.view.physicalSize = const Size(450, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DeskBoardMode.set(true);
    addTearDown(() => DeskBoardMode.set(false));
    final node = _Node();
    // A desk with a drawing already on it is shown; an empty one is not (a first stroke is the agent's to make).
    node.desks['twin-space/twin-room'] = [
      {'id': 'n0', 'kind': 'note', 'x': 10, 'y': 10, 'w': 120, 'h': 90, 'text': 'first'},
    ];
    final api = FakeMessengerApi()
      ..chatList = [chatOf()]
      ..messages['chat1'] = [msg(r'$1', 'Hello', ts: 1)];
    final deps = _deps(node, api);
    await deps.messengers!.init();
    await tester.pumpWidget(MaterialApp(home: BridgedRoomPage(dependencies: deps, repo: deps.messengers!, api: api, chatId: 'chat1', platformName: 'Telegram', agents: deps.agentApi)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Desk').first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('board-tool-pen')));
    await tester.pump();
    final g = await tester.startGesture(const Offset(300, 400));
    for (var i = 1; i <= 8; i++) {
      await g.moveBy(const Offset(20, 10));
    }
    await g.up();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Let a poll of the desk come round, as it does every few seconds.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<FreeDesk>(find.byType(FreeDesk)).controller.state.items, hasLength(2), reason: 'the screen still shows it');
    expect(node.desks['twin-space/twin-room'], hasLength(2), reason: 'the node kept the stroke');
    await tester.pumpWidget(const SizedBox());
  });
}
