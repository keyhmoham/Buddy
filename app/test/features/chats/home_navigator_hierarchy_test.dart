import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/features/chats/presentation/new_chat_page.dart';
import 'package:tooti/src/features/feed/presentation/search_feed_screen.dart';
import 'package:tooti/src/features/messengers/presentation/groups/new_group_page.dart';

import '../../support/find_parts.dart';
import '../messengers/fakes.dart';
import '../messengers/themed.dart';

/// On a phone the home screen draws its floating app bar and tab pill as
/// siblings of the tab bodies. A route is only above them when it lives on the
/// app's own (root) navigator. The Chats tab used to host a navigator of its
/// own, so everything opened from it (sheets and pages alike) sat *inside* the
/// tab body, below the pills, which then drew over it.
void main() {
  const whatsapp = MessengerPlatform(
    id: 'whatsapp',
    name: 'WhatsApp',
    state: 'up',
    support: 'supported',
    logins: [MessengerLogin(id: 'L1', name: 'Me', state: 'CONNECTED', platform: 'whatsapp')],
    startChat: StartChatInfo(supported: true, hint: 'Phone number with country code', example: '+15551234567'),
  );
  const group = GroupType(
    id: 'group',
    description: 'a group chat',
    name: GroupFieldRule(allowed: true, maxLength: 20),
    participants: GroupFieldRule(allowed: true, required: true, minLength: 1),
  );

  FakeMessengerApi api() => FakeMessengerApi()
    ..platformList = const [whatsapp]
    ..groupTypesFor = const GroupTypes(types: [group])
    ..chatList = [
      const BridgedChat(id: 'dana', platform: 'whatsapp', title: 'Dana Whitfield', kind: 'dm', loginId: 'L1'),
    ];

  Future<void> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final deps = fakeDeps(messenger: api());
    // These flows start in the Chats tab; the home opens on the Assistant.
    await tester.pumpWidget(
      deps.wrap(themedHost(themePacks.first, false, const SearchFeedScreen(initialMobileTab: HomeMobileTab.chats))),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> compose(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('New'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(item));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  void expectOnRoot(WidgetTester tester, Finder inRoute, String what) {
    final context = tester.element(inRoute.first);
    expect(
      Navigator.of(context),
      same(Navigator.of(context, rootNavigator: true)),
      reason: '$what must sit on the app navigator, above the home tab pill and app bar, not inside the Chats tab',
    );
  }

  testWidgets('the New room or group form and its people sheet open above the home chrome', (tester) async {
    await openHome(tester);
    await compose(tester, 'New room or group');
    expect(find.byType(NewGroupForm), findsOneWidget);
    expectOnRoot(tester, find.byType(NewGroupForm), 'the new room or group form');
    // The room is the first choice; a network's group form is the next.
    await tester.tap(chipNamed('WhatsApp'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Add'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Add people'), findsWidgets);
    expectOnRoot(tester, find.text('Add people'), 'the add-people sheet');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the in-app New chat sheet opens above the home chrome', (tester) async {
    await openHome(tester);
    await compose(tester, 'New chat');
    expect(find.byType(NewChatSheet), findsOneWidget);
    expectOnRoot(tester, find.byType(NewChatSheet), 'the New chat sheet');
    await tester.pumpWidget(const SizedBox());
  });
}
