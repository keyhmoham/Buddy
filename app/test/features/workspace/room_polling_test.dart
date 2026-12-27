import 'dart:async';

import 'package:buddy/src/core/live/live_event.dart';
import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/domain/models/room_message.dart';
import 'package:buddy/src/domain/models/room_work.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fake_buddy_service.dart';
import '../../navigation.dart';
import '../../support/test_app.dart';

typedef _Page = ({
  List<RoomMessage> messages,
  String working,
  String workingDetail,
  bool hasMore
});

class _Service extends FakeBuddyService {
  Completer<_Page>? pending;
  int pendingCalls = 0;
  bool failSending = false;
  List<WorkEntry> entries = [];

  @override
  Future<({List<WorkRun> live, List<WorkRun> queued, List<WorkEntry> entries})>
      roomWork(String spaceId, {int limit = 40}) async =>
          (live: <WorkRun>[], queued: <WorkRun>[], entries: entries);

  @override
  Future<RoomMessage> sendRoomMessage(
      String spaceId, String roomId, String body,
      {List<String> mentions = const [],
      List<String> attachments = const [],
      String replyTo = ''}) {
    if (failSending) {
      throw const ApiException('UNAVAILABLE', 'Test send failure');
    }
    return super.sendRoomMessage(spaceId, roomId, body,
        mentions: mentions, attachments: attachments, replyTo: replyTo);
  }

  @override
  Future<_Page> fetchRoomMessages(String spaceId, String roomId,
      {int limit = 50, DateTime? before}) {
    if (pending != null && roomId == 'a1') {
      pendingCalls++;
      return pending!.future;
    }
    return super
        .fetchRoomMessages(spaceId, roomId, limit: limit, before: before);
  }
}

RoomMessage _message(String id, String room, String body) => RoomMessage(
      id: id,
      spaceId: FakeBuddyService.atlasId,
      roomId: room,
      senderId: '00000000000000010000000000000099',
      body: body,
      createdAt: DateTime.utc(2026),
    );

void main() {
  tearDown(() => TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .clearAllTestValues());
  /// Opens the general room of Atlas; the function it returns plays the node
  /// saying that the room changed.
  Future<VoidCallback> open(WidgetTester tester, _Service service) async {
    SharedPreferences.setMockInitialValues({
      'buddy.session':
          '{"account_id":"00000000000000010000000000000001","handle":"test",'
              '"token":"x","private_key":"","public_key":"",'
              '"home_space_id":"00000000000000010000000000000002"}'
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    final app = TestApp(service);
    await tester.pumpWidget(app.app);
    await tester.pumpAndSettle();
    await openSpaceRoom(tester);
    return () => app.live.deliver(const LiveEvent('room', space: FakeBuddyService.atlasId, room: 'a1'));
  }

  testWidgets('the room\'s Work button shows what its agents did',
      (tester) async {
    final service = _Service()
      ..entries = [
        WorkEntry(
            at: DateTime.now(),
            kind: 'done',
            runId: 't1:bot',
            turnId: 't1',
            roomId: 'a1',
            botId: 'bot',
            botName: 'AssistBot',
            prompt: 'Summarise the market',
            durationMs: 4000),
        WorkEntry(
            at: DateTime.now(),
            kind: 'done',
            runId: 't2:bot',
            turnId: 't2',
            roomId: 'a2',
            botId: 'bot',
            botName: 'OtherRoomBot'),
      ];
    await open(tester, service);
    // Work lives in the header's 3-dot menu.
    await tester.tap(find.byIcon(AppIcons.more));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(find.text('AssistBot'), findsOneWidget);
    expect(find.textContaining('Summarise the market'), findsOneWidget);
    expect(find.text('OtherRoomBot'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('failed send preserves the room composer draft', (tester) async {
    final service = _Service()..failSending = true;
    await open(tester, service);
    final composer = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.hintText == 'Message general');
    await tester.enterText(composer, 'Keep my instruction');
    // An empty composer shows the microphone; the send button appears once the field has text.
    await tester.pump();
    await tester.tap(find.widgetWithIcon(IconButton, AppIcons.send).last);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(composer).controller!.text,
        'Keep my instruction');
    expect(find.textContaining('Send failed:'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'same-size message page rotation updates the visible conversation',
      (tester) async {
    final service = _Service();
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      _message('old', 'a1', 'Old delivery')
    ];
    final changed = await open(tester, service);
    expect(find.textContaining('Old delivery'), findsOneWidget);
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      _message('new', 'a1', 'Corrected delivery')
    ];
    changed();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Corrected delivery'), findsOneWidget);
    expect(find.textContaining('Old delivery'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'late room response cannot replace a different room or its composer',
      (tester) async {
    final service = _Service();
    service.roomMessages['${FakeBuddyService.atlasId}/a2'] = [
      _message('ideas', 'a2', 'Ideas room content')
    ];
    service.chats.add(ChatSummary(
      spaceId: FakeBuddyService.atlasId,
      roomId: 'a2',
      spaceName: 'Atlas Collective',
      roomName: 'Ideas',
      role: 'owner',
      lastBody: 'Ideas room content',
      lastSenderId: '00000000000000010000000000000001',
      lastSenderName: 'Sam',
      updatedAt: DateTime(2026, 3, 5, 18, 5),
    ));
    final changed = await open(tester, service);
    final composer = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.hintText == 'Message general');
    await tester.enterText(composer, 'Draft for general');
    final pending = Completer<_Page>();
    service.pending = pending;
    changed();
    await tester.pump();
    expect(service.pendingCalls, 1);
    changed();
    await tester.pump(const Duration(seconds: 4));
    expect(service.pendingCalls, 1, reason: 'one read of a room at a time');
    // Ideas is a row of the chats list (it has a message); open it from there.
    await tester.tap(find.textContaining('Ideas room content').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ideas room content'), findsWidgets);
    final other = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.hintText == 'Message Ideas');
    expect(tester.widget<TextField>(other).controller!.text, isEmpty);
    pending.complete((
      messages: [_message('late', 'a1', 'Late general response')],
      working: 'old-worker',
      workingDetail: 'Old task',
      hasMore: false,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Ideas room content'), findsWidgets);
    expect(find.textContaining('Late general response'), findsNothing);
    expect(find.text('old-worker'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
