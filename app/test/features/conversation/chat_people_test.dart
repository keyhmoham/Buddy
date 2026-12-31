import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/l10n/l10n.dart';
import 'package:tooti/src/domain/models/bot.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/chats/presentation/chat_page.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';
import 'package:tooti/src/shared/navigation/app_routes.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';
import '../messengers/themed.dart';

/// From a chat to the profile of who is in it, and from the profile to a chat.
void main() {
  Widget app(Widget home, {String lang = 'en'}) => MaterialApp(
    locale: Locale(lang),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(430, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  const maya = '00000000000000010000000000000042';

  for (final lang in ['en', 'fa']) {
    testWidgets('a profile opens in "$lang", and its Message button opens the chat with the person', (t) async {
      phone(t);
      final deps = fakeDeps();
      await t.pumpWidget(
        deps.wrap(
          app(
            lang: lang,
            Builder(
              builder: (c) => TextButton(
                onPressed: () => AppRoutes.current.open(c, AppPaths.person(maya), known: 'maya'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.textContaining('member-$maya'), findsWidgets);
      await t.tap(find.byKey(const ValueKey('profile-message')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ChatPage), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('a face in a room opens the profile of the person or agent who wrote', (t) async {
    phone(t);
    final deps = TestApp(FakeTootiService());
    RoomMessage m(String id, String who, {bool agent = false}) => RoomMessage(
      id: id,
      spaceId: 's',
      roomId: 'r',
      senderId: who,
      senderName: who,
      senderIsAgent: agent,
      body: 'hello from $who',
      createdAt: DateTime(2026, 3, 4, 9),
    );
    await t.pumpWidget(
      deps.wrap(
        app(
          Scaffold(
            body: RoomChat(
              room: 'general',
              messages: [m('m1', maya), m('m2', 'agent-acc', agent: true), m('m3', 'stranger-agent', agent: true)],
              me: 'me',
              spaceId: FakeTootiService.atlasId,
              roomId: 'a1',
              bare: true,
              mentionable: const [
                Bot(
                  id: 'agent-1',
                  ownerId: '',
                  accountId: 'agent-acc',
                  name: 'AssistBot',
                  vmType: '',
                  status: '',
                  avatar: '',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('avatar-m3')), findsNothing, reason: 'an agent nobody here knows has no profile');
    await t.tap(find.byKey(const ValueKey('avatar-m1')));
    await t.pumpAndSettle();
    expect(find.textContaining('member-$maya'), findsWidgets);
    Navigator.of(t.element(find.textContaining('member-$maya').first)).pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('avatar-m2')));
    await t.pumpAndSettle();
    expect(find.text('AssistBot'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
