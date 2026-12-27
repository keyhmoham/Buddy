import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/design/widgets/chat_parts.dart';
import 'package:buddy/src/design/widgets/floating_chat_header.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';

/// A messenger chat wears the same chrome as a Decillion chat: a floating, rounded app bar
/// that collapses as the person comes back down to the latest messages, and a floating,
/// rounded composer that does not touch the edges of the screen.
void main() {
  late FakeMessengerApi api;
  late MessengerRepository repo;

  Future<void> open(WidgetTester tester, {int messages = 1, Size size = const Size(900, 1600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = FakeMessengerApi()
      ..chatList = [chatOf()]
      ..messages['chat1'] = [for (var i = 1; i <= messages; i++) msg('\$$i', 'message number $i', ts: i, me: i.isEven)];
    repo = MessengerRepository(api);
    await repo.init();
    await tester.pumpWidget(
      fakeDeps(messenger: api).wrap(
        MaterialApp(
          home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'Telegram'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  }

  double barHeight(WidgetTester tester) => tester.getSize(find.byType(FloatingChatPill)).height;

  testWidgets('the app bar is a floating, rounded glass pill, inset from the screen edges', (tester) async {
    await open(tester);
    expect(find.byType(FloatingChatHeader), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    final pill = tester.getRect(find.byType(FloatingChatPill));
    expect(pill.left, 0, reason: 'the pill frame spans the width and insets its glass itself');
    final glass = tester.getRect(
      find.descendant(of: find.byType(FloatingChatPill), matching: find.byType(ChatIsland)).first,
    );
    expect(glass.left, greaterThanOrEqualTo(8), reason: 'the glass floats off the edge');
    expect(glass.right, lessThanOrEqualTo(900 - 8));
    expect(find.text('Dana'), findsWidgets);
    await close(tester);
  });

  testWidgets('the bar keeps one fixed slim height, however the chat is scrolled', (tester) async {
    await open(tester, messages: 60);
    final slim = barHeight(tester);
    expect(slim, closeTo(ChatMetrics.header, 1));
    // Going back to the oldest messages leaves it as it was.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 6000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 6000));
    await tester.pump();
    expect(barHeight(tester), closeTo(slim, .5), reason: 'the bar never grows');
    await close(tester);
  });

  testWidgets('on a phone the bar keeps the subtitle and the composer still fits', (tester) async {
    await open(tester, size: const Size(390, 800));
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'a line\nand another\nand a third');
    await tester.pump();
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
