import 'package:buddy/src/data/repositories/agent_overlay_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('a chat nobody asked about still gets its room, so its desk and whiteboard open', () async {
    final api = FakeAgentApi()..openedSpace = 's1'..openedRoom = 'r1';
    final c = AgentChatController(api, platform: 'telegram', chatId: 'c1');
    await c.load();
    expect(c.hasDesk, isTrue);
    expect((c.spaceId, c.roomId), ('s1', 'r1'));
  });

  test('a node that cannot open the room leaves the desk closed and the chat working', () async {
    final c = AgentChatController(FakeAgentApi(), platform: 'telegram', chatId: 'c1');
    await c.load();
    expect(c.hasDesk, isFalse);
    expect(c.loaded, isTrue);
  });
}
