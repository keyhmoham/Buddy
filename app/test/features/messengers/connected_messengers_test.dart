import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/features/messengers/presentation/connected_messengers_page.dart';

import 'fakes.dart';

void main() {
  testWidgets('a node without messengers says so, and Try again finds it once it is up (no app restart)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeMessengerApi()..isAvailable = false;
    final repo = MessengerRepository(api);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MessengersPanel(repo: repo, api: api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Messengers are not available'), findsOneWidget);
    expect(find.textContaining('no messengers switched on'), findsOneWidget);

    api.isAvailable = true;
    api.platformList = const [
      MessengerPlatform(
        id: 'whatsapp',
        name: 'WhatsApp',
        state: 'up',
        support: 'supported',
        flows: [LoginFlow(id: 'qr', name: 'QR')],
      ),
    ];
    await tester.tap(find.byKey(const ValueKey('retry-messengers')));
    await tester.pumpAndSettle();
    expect(repo.available, isTrue);
    expect(find.text('Messengers are not available'), findsNothing);
    expect(find.text('WhatsApp'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });

  Future<(FakeMessengerApi, MessengerRepository)> panelWith(WidgetTester tester, bool? agentsOutside) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeMessengerApi()
      ..platformList = [
        MessengerPlatform(
          id: 'telegram',
          name: 'Telegram',
          state: 'up',
          support: 'supported',
          logins: [MessengerLogin(id: 'L1', name: 'Ann', state: 'CONNECTED', agentsOutside: agentsOutside)],
        ),
      ];
    final repo = MessengerRepository(api);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MessengersPanel(repo: repo, api: api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('login-telegram-L1')));
    await tester.pumpAndSettle();
    return (api, repo);
  }

  testWidgets('agents are turned on for the messenger’s own app only after the person reads what it means', (
    tester,
  ) async {
    final (api, _) = await panelWith(tester, false);
    await tester.tap(find.text('Turn on agents in the Telegram app'));
    await tester.pumpAndSettle();
    expect(find.textContaining('stays connected all the time'), findsOneWidget);
    expect(api.agentsOutside, isEmpty);
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(api.agentsOutside, ['telegram:L1:true']);
  });

  testWidgets('an account whose agents answer outside says so, and one tap turns it off', (tester) async {
    final (api, _) = await panelWith(tester, true);
    expect(find.textContaining('agents answer in its app', findRichText: true), findsWidgets);
    await tester.tap(find.text('Turn off agents in the Telegram app'));
    await tester.pumpAndSettle();
    expect(api.agentsOutside, ['telegram:L1:false']);
  });

  testWidgets('an account that cannot have agents outside is not offered them', (tester) async {
    await panelWith(tester, null);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.textContaining('agents in the'), findsNothing);
  });
}
