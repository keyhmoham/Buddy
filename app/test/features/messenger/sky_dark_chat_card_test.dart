import 'package:buddy/src/data/models/messenger.dart';
import 'package:buddy/src/core/theme/default_theme_packs.dart';
import 'package:buddy/src/features/messenger/presentation/messenger_panel.dart';
import 'package:buddy/src/shared/widgets/liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../bridges/fakes.dart';
import '../bridges/themed.dart';

/// Sky in dark mode draws the Chats cards without the glass outline; light mode and every other
/// pack keep it.
void main() {
  Future<bool?> rimOf(WidgetTester tester, {required bool sky, required bool dark}) async {
    final pack = sky ? DefaultThemePacks.sky : DefaultThemePacks.paper;
    final api = FakeMessengerApi()
      ..streaming = false
      ..platformList = [
        const MessengerPlatform(
          id: 'telegram',
          name: 'Telegram',
          state: 'up',
          support: 'supported',
          logins: [MessengerLogin(id: 'l', name: 'me', state: 'CONNECTED')],
        ),
      ]
      ..chatList = [
        BridgedChat(id: 'c1', platform: 'telegram', title: 'Person', kind: 'dm', activityAt: 2000000000000),
      ];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      themedHost(pack, dark, MessengerPanel(dependencies: fakeDeps(messenger: api), embedded: true)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    final glass = find.ancestor(of: find.text('Person'), matching: find.byType(LiquidGlass));
    final rim = glass.evaluate().isEmpty ? null : tester.widget<LiquidGlass>(glass.first).rim;
    await tester.pumpWidget(const SizedBox());
    return rim;
  }

  testWidgets('sky dark: chat card has no rim', (tester) async {
    expect(await rimOf(tester, sky: true, dark: true), false);
  });
  testWidgets('sky light: chat card keeps its rim', (tester) async {
    expect(await rimOf(tester, sky: true, dark: false), true);
  });
}
