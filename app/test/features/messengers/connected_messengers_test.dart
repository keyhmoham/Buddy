import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:buddy/src/features/messengers/presentation/connected_messengers_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
