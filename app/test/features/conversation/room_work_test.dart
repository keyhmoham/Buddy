import 'package:buddy/src/core/live/live_event.dart';
import 'package:buddy/src/core/live/live_writers.dart';
import 'package:buddy/src/domain/models/room_work.dart';
import 'package:buddy/src/features/conversation/presentation/room_work.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

WorkRun _run(String turn, String status,
        {String room = 'room-1', String bot = 'bot-a', String name = 'Ada'}) =>
    WorkRun(
        runId: '$turn:$bot',
        turnId: turn,
        roomId: room,
        botId: bot,
        botName: name,
        status: status,
        prompt: 'Draft the launch post');

/// A node whose room has whatever work, drafts and questions a test sets.
class _Node extends FakeBuddyService {
  List<WorkRun> live = [];
  List<WorkRun> queued = [];
  List<WorkEntry> entries = [];
  List<AgentQuestion> asked = [];
  List<LiveWriter> activity = [];
  final cancelled = <String>[];
  final resumed = <String>[];
  final answers = <String>[];

  @override
  Future<({List<WorkRun> live, List<WorkRun> queued, List<WorkEntry> entries})>
      roomWork(String spaceId, {int limit = 40}) async =>
          (live: live, queued: queued, entries: entries);

  @override
  Future<List<AgentQuestion>> agentQuestions(String spaceId) async => asked;

  @override
  Future<void> cancelTurn(String turnId) async {
    cancelled.add(turnId);
    live = [];
    queued = [];
    activity = [];
  }

  @override
  Future<void> resumeTurn(String turnId) async => resumed.add(turnId);

  @override
  Future<void> answerAgent(
      String spaceId, AgentQuestion question, String answer) async {
    answers.add('${question.id}:$answer');
    asked = [];
  }
}

Future<List<String>> _pumpChat(WidgetTester tester, _Node node) async {
  final sent = <String>[];
  final app = TestApp(node);
  await tester.pumpWidget(app.wrap(MaterialApp(
    home: Scaffold(
      body: RoomChat(
        room: 'Launch',
        messages: const [], spaceId: 'space-1',
        roomId: 'room-1',
        onSend: (body, mentions, attachments, {replyTo = ''}) async =>
            sent.add('$body|${mentions.join(',')}'),
      ),
    ),
  )));
  await tester.pump();
  app.live.deliver(LiveEvent('activity', room: 'room-1', data: {'writers': node.activity}));
  await tester.pump(const Duration(milliseconds: 100));
  return sent;
}

/// Disposes the chat so its polling stops before the test ends.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('agent work shows once in the thread, with one Stop',
      (tester) async {
    final node = _Node()
      ..live = [_run('t1', 'running')]
      ..queued = [_run('t2', 'queued', name: 'Bo', bot: 'bot-b')]
      ..activity = const [LiveWriter(key: 'ada', agent: 'Ada', detail: 'searching')];
    await _pumpChat(tester, node);
    await tester.pump(const Duration(milliseconds: 100));

    // What the agent does is said once, below the messages, with the queue.
    expect(find.textContaining('searching'), findsOneWidget);
    expect(find.textContaining('+1 waiting'), findsOneWidget);
    expect(find.textContaining('is working'), findsNothing);
    // One Stop: the composer's.
    expect(find.byTooltip('Stop the work in progress'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);

    // Typing turns it back into Send.
    await tester.enterText(find.byType(TextField), 'also add a picture');
    await tester.pump();
    expect(find.byTooltip('Stop the work in progress'), findsNothing);
    expect(find.byTooltip('Send'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    await tester.tap(find.byTooltip('Stop the work in progress'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(node.cancelled, unorderedEquals(['t1', 't2']));
    expect(find.textContaining('searching'), findsNothing);
    // An empty composer offers the microphone, not Send; the point is that Stop is gone.
    expect(find.byTooltip('Stop the work in progress'), findsNothing);
    await _close(tester);
  });

  testWidgets('the answer shows as the agent writes it', (tester) async {
    final node = _Node()
      ..live = [_run('t1', 'running')]
      ..activity = const [
        LiveWriter(key: 'ada', agent: 'Ada', text: 'Here is a first take on the post')
      ];
    await _pumpChat(tester, node);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Here is a first take on the post'), findsOneWidget);
    expect(find.textContaining('writing'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('an agent\'s question is answered with a tap, not repeated',
      (tester) async {
    final node = _Node()
      ..asked = const [
        AgentQuestion(
            id: 'q1',
            botId: 'bot-a',
            agent: 'Ada',
            roomId: 'room-1',
            question: 'Which audience?',
            options: ['Builders', 'People']),
        // Another room's question stays there.
        AgentQuestion(
            id: 'q2',
            botId: 'bot-a',
            agent: 'Ada',
            roomId: 'room-2',
            question: 'Elsewhere?',
            options: ['Somewhere']),
      ];
    await _pumpChat(tester, node);
    expect(find.text('Answer Ada'), findsOneWidget);
    // The question is the agent's message in the thread, not shown again.
    expect(find.text('Which audience?'), findsNothing);
    expect(find.text('Somewhere'), findsNothing);
    expect(find.widgetWithText(TextField, 'Answer Ada…'), findsOneWidget);
    await tester.tap(find.text('People'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(node.answers, ['q1:People']);
    expect(find.text('Answer Ada'), findsNothing);
    await _close(tester);
  });

  testWidgets('a failed run can be sent to its agent again', (tester) async {
    final node = _Node()
      ..entries = [
        WorkEntry(
            at: DateTime.now(),
            kind: 'failed',
            runId: 't1:bot-a',
            turnId: 't1',
            roomId: 'room-1',
            botId: 'bot-a',
            botName: 'Ada',
            error: 'the model provider timed out',
            prompt: 'Draft the launch post'),
      ];
    final sent = await _pumpChat(tester, node);
    expect(find.text('Ada couldn’t finish: the model provider timed out'),
        findsOneWidget);
    await tester.tap(find.text('Run again'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sent, ['Draft the launch post|bot-a']);
    expect(find.textContaining('couldn’t finish'), findsNothing);
    await _close(tester);
  });

  testWidgets('interrupted work is retried as it was', (tester) async {
    final node = _Node()..live = [_run('t1', 'blocked')];
    await _pumpChat(tester, node);
    expect(find.text('Ada was interrupted'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(node.resumed, ['t1']);
    await _close(tester);
  });

  testWidgets('Work lists what runs, what waits and what ran', (tester) async {
    final node = _Node()
      ..live = [_run('t1', 'running')]
      ..queued = [_run('t2', 'queued', name: 'Bo', bot: 'bot-b')]
      ..entries = [
        WorkEntry(
            at: DateTime.now(),
            kind: 'done',
            runId: 't0:bot-a',
            turnId: 't0',
            roomId: 'room-1',
            botId: 'bot-a',
            botName: 'Cy',
            prompt: 'Find three competitors',
            durationMs: 65000),
      ];
    await _pumpChat(tester, node);
    await tester.tap(find.byTooltip('Work'));
    // The working dots keep animating: pump through the sheet's opening.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.textContaining('1 min 5 s'), findsOneWidget);
    // Running work is stopped from the composer; a waiting request is
    // dropped here.
    expect(find.text('Stop'), findsNothing);
    await tester.tap(find.text('Remove'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(node.cancelled, ['t2']);
    await _close(tester);
  });

  testWidgets('a leading slash offers the prompt commands', (tester) async {
    await _pumpChat(tester, _Node());
    await tester.enterText(find.byType(TextField), '/');
    await tester.pump();
    expect(find.text('/btw'), findsOneWidget);
    expect(find.text('/ask'), findsOneWidget);
    expect(find.text('/fresh'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '/f');
    await tester.pump();
    expect(find.text('/btw'), findsNothing);
    await tester.tap(find.text('Fresh start'));
    await tester.pump();
    expect(find.widgetWithText(TextField, '/fresh '), findsOneWidget);
    expect(find.text('Fresh start'), findsNothing);
    await _close(tester);
  });

  testWidgets('work opens as a full-height drawer on a desktop window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpChat(tester, _Node());
    await tester.tap(find.byTooltip('Work'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final copy = find.text('No agent has worked in this room yet.');
    expect(copy, findsOneWidget);
    expect(tester.getTopLeft(copy).dx, greaterThan(900));
    RenderObject? node = tester.renderObject(copy);
    var fullHeight = false;
    while (node != null) {
      if (node is RenderBox && (node.size.height - 900).abs() < 1) {
        fullHeight = true;
        expect(node.size.width, lessThanOrEqualTo(520));
        break;
      }
      node = node.parent;
    }
    expect(fullHeight, isTrue);
    await _close(tester);
  });

  test('the work of a room is only that room\'s, and is read again when it changes', () async {
    final node = _Node()
      ..live = [_run('t1', 'running'), _run('t9', 'running', room: 'room-2')]
      ..queued = [_run('t3', 'queued', room: 'room-2')];
    final app = TestApp(node);
    const place = (space: 'space-1', room: 'room-1');
    final work = app.container.listen(roomWorkProvider(place), (_, _) {});
    await pumpEventQueue();
    expect(work.read().live.map((r) => r.turnId), ['t1']);
    expect(work.read().queued, isEmpty);

    node.queued = [_run('t4', 'queued')];
    app.live.deliver(const LiveEvent('work', space: 'space-1', room: 'room-1'));
    await pumpEventQueue();
    expect(work.read().queued.map((r) => r.turnId), ['t4']);

    await app.read(roomWorkProvider(place).notifier).stopAll();
    expect(node.cancelled, ['t1', 't4']);
    expect(work.read().busy, isFalse);
  });
}
