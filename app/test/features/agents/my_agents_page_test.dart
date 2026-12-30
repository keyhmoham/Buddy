import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/bot.dart';
import 'package:tooti/src/features/agents/presentation/my_agents_page.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

class _Owner extends FakeTootiService {
  @override
  Future<List<Bot>> fetchBots({int limit = 100, int offset = 0}) async => const [
    Bot(id: 'a', ownerId: 'me', accountId: 'acct-a', name: 'Nova Helper', vmType: 'harness', status: 'running'),
  ];
}

void main() {
  testWidgets('the person\'s agents and apps are on two tabs, with no word "bot"', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TestApp(_Owner()).wrap(const MaterialApp(home: MyAgentsPage())));
    await tester.pumpAndSettle();
    expect(find.text('Nova Helper'), findsOneWidget);
    expect(find.byTooltip('More'), findsOneWidget);
    await tester.tap(find.text('Apps'));
    await tester.pumpAndSettle();
    expect(find.text('Nova Helper'), findsNothing);
    expect(find.text('No apps of yours yet'), findsOneWidget);
    expect(find.textContaining(RegExp('bot', caseSensitive: false)), findsNothing);
  });
}
