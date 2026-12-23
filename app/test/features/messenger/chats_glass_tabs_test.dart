import 'package:buddy/src/core/theme/default_theme_packs.dart';
import 'package:buddy/src/data/models/messenger.dart';
import 'package:buddy/src/features/messenger/presentation/messenger_panel.dart';
import 'package:buddy/src/shared/widgets/liquid_glass.dart';
import 'package:buddy/src/shared/widgets/segmented_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../bridges/fakes.dart';
import '../bridges/themed.dart';

void main() {
  testWidgets('chats use the glass card and the shared tab bar with small counts', (tester) async {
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
      themedHost(DefaultThemePacks.sky, true, MessengerPanel(dependencies: fakeDeps(messenger: api), embedded: true)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final card = tester.widget<LiquidGlass>(
      find.ancestor(of: find.text('Person'), matching: find.byType(LiquidGlass)).first,
    );
    expect(card.sheenExtent, isNotNull);

    final bar = find.byKey(const ValueKey('chat-filters'));
    expect(tester.widget(bar), isA<SegmentedTabBar>());
    final caption = tester.widget<RichText>(
      find.descendant(of: bar, matching: find.textContaining('Messengers 1', findRichText: true)).first,
    );
    final spans = <TextSpan>[];
    caption.text.visitChildren((s) {
      if (s is TextSpan && s.text != null) spans.add(s);
      return true;
    });
    final count = spans.firstWhere((s) => s.text == ' 1');
    expect(count.style!.fontSize, lessThan(12.5));
    expect(count.style!.color!.a, closeTo(.6, .01));
    await tester.pumpWidget(const SizedBox());
  });
}
