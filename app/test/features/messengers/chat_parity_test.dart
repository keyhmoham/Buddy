import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/widgets/floating_chat_header.dart';
import 'package:buddy/src/design/widgets/segmented_tab_bar.dart';
import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/features/chats/presentation/chat_page.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';
import 'fakes.dart';
import 'themed.dart';

/// A network's chat and a direct chat are laid out the same: the header, the Desk and Chat tabs and
/// the composer sit at the same places on the same screen.
void main() {
  for (final size in const [Size(450, 900), Size(1400, 900)]) {
    parity(size);
  }
}

void parity(Size size) {
  Future<Map<String, Rect>> rects(WidgetTester tester, TestApp app, Widget page, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app.wrap(MaterialApp(home: page)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    Rect of(Finder f) => f.evaluate().isEmpty ? Rect.zero : tester.getRect(f.first);
    return {
      'header': of(find.byType(FloatingChatHeader)),
      'tabs': of(find.byType(SegmentedTabBar)),
      'composer': of(find.byType(TextField).last),
      'menu': of(find.byIcon(AppIcons.menu)),
    };
  }

  testWidgets(
    'header, tabs, library button and composer sit where a direct chat has them at ${size.width.toInt()} wide',
    (tester) async {
      final api = FakeMessengerApi()
        ..chatList = [chatOf(caps: const BridgedCaps(reply: true, reaction: true, files: true, voice: true))]
        ..messages['chat1'] = [msg(r'$1', 'Hello', ts: 1)];
      final deps = fakeDeps(messenger: api);
      await deps.messengers!.init();
      final bridged = await rects(
        tester,
        deps,
        BridgedRoomPage(repo: deps.messengers!, api: api, chatId: 'chat1', platformName: 'Telegram'),
        size,
      );
      await tester.pumpWidget(const SizedBox());

      final direct = await rects(
        tester,
        fakeDeps(),
        const ChatPage(
          chat: ChatSummary(
            spaceId: FakeBuddyService.homeId,
            roomId: 'direct-1',
            direct: true,
            spaceName: 'Direct',
            roomName: 'Dana',
            role: 'owner',
            peer: ChatPeer(id: 'peer-1', handle: 'dana', name: 'Dana'),
          ),
        ),
        size,
      );
      for (final k in direct.keys) {
        expect(bridged[k], direct[k], reason: '$k differs: messenger ${bridged[k]} vs direct ${direct[k]}');
      }
    },
  );
}
