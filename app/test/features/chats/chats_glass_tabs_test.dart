import 'package:buddy/src/design/tokens/app_text.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:buddy/src/design/widgets/segmented_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../messengers/fakes.dart';
import '../messengers/themed.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';

void main() {
  testWidgets('chats lie on one plain card, under the shared tab bar with small counts', (tester) async {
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
        BridgedChat(id: 'c1', platform: 'telegram', title: 'Person', kind: 'dm', unread: 7, activityAt: 2000000000000),
      ];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      themedHost(DefaultThemePacks.sky, true, MessengerPanel(dependencies: fakeDeps(messenger: api), embedded: true)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // The list is one plain card: nothing of the page is blurred behind it.
    expect(
      find.ancestor(of: find.text('Person'), matching: find.byType(BackdropFilter)),
      findsNothing,
    );

    final bar = find.byKey(const ValueKey('chat-filters'));
    expect(tester.widget(bar), isA<SegmentedTabBar>());
    // Only what is unread is counted, and only once: on All.
    final caption = tester.widget<RichText>(
      find.descendant(of: bar, matching: find.textContaining(RegExp(r'^All \d+$'), findRichText: true)).first,
    );
    final spans = <TextSpan>[];
    caption.text.visitChildren((s) {
      if (s is TextSpan && s.text != null) spans.add(s);
      return true;
    });
    final count = spans.firstWhere((s) => int.tryParse(s.text!) != null);
    expect(int.parse(count.text!), greaterThanOrEqualTo(7));
    expect(count.style!.fontSize, AppText.small);
    expect(find.descendant(of: bar, matching: find.text('Messengers')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
