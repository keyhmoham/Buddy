import 'package:buddy/src/data/repositories/my_places.dart';
import 'package:buddy/src/domain/models/bot.dart';
import 'package:buddy/src/features/conversation/data/chat_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeBuddyService {
  static const mine = Bot(
    id: 'own',
    ownerId: 'me',
    accountId: 'acct-own',
    name: 'Mine',
    kind: 'agent',
    status: 'running',
    vmType: '',
  );
  bool assistantFails = false;
  int spaceReads = 0;

  @override
  Future<Bot?> fetchDmAssistant() => assistantFails ? Future.error(StateError('no answer')) : Future.value(mine);

  @override
  Future<List<Bot>> fetchSpaceBots(String spaceId) async {
    spaceReads++;
    return const [
      mine,
      Bot(
        id: 'agent',
        ownerId: 'x',
        accountId: 'acct-agent',
        name: 'Agent',
        kind: 'agent',
        status: 'running',
        vmType: '',
      ),
      Bot(id: 'app', ownerId: 'x', accountId: 'acct-app', name: 'App', kind: 'tool', status: 'running', vmType: ''),
    ];
  }
}

void main() {
  const HelpersOf invited = (space: 's1', invited: true, agent: null);
  const HelpersOf alone = (space: 's1', invited: false, agent: null);

  test('the own assistant comes first and once, apps are apart', () async {
    final app = TestApp(_Node())..signIn();
    app.container.listen(chatHelpersProvider(invited), (_, _) {});
    final helpers = await app.read(chatHelpersProvider(invited).future);
    expect([for (final b in helpers.agents) b.id], ['own', 'agent']);
    expect([for (final b in helpers.apps) b.id], ['app']);
  });

  test('an assistant that cannot be read leaves the others', () async {
    final app = TestApp(_Node()..assistantFails = true)..signIn();
    app.container.listen(chatHelpersProvider(invited), (_, _) {});
    final helpers = await app.read(chatHelpersProvider(invited).future);
    expect([for (final b in helpers.agents) b.id], ['own', 'agent']);
  });

  test('two chats of a space read its bots once', () async {
    final node = _Node();
    final app = TestApp(node)..signIn();
    app.container
      ..listen(chatHelpersProvider(invited), (_, _) {})
      ..listen(chatHelpersProvider(alone), (_, _) {});
    await app.read(chatHelpersProvider(invited).future);
    await app.read(chatHelpersProvider(alone).future);
    expect(node.spaceReads, 1);
    expect(app.read(spaceBotsProvider('s1')).value, hasLength(3));
  });
}
