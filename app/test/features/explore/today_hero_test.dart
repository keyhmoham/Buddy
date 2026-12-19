import 'package:buddy/src/app_dependencies.dart';
import 'package:buddy/src/features/explore/today_controller.dart';
import 'package:buddy/src/features/explore/today_hero.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';

/// A node with one approval waiting, a task that needs the person, a working
/// one, a suggestion, a finished one, and a brief with a meeting.
class _Node extends FakeBuddyService {
  final calls = <String>[];
  final bodies = <String, Map<String, dynamic>>{};
  bool answered = false;

  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    final key = '$namespace.$action';
    calls.add(key);
    bodies[key] = body;
    switch (key) {
      case 'proactive.tasks_list':
        return {
          'tasks': [
            {
              'id': 't1',
              'status': 'needs_input',
              'title': 'Reply to Priya',
              'summary': 'Which price list?',
            },
            {'id': 't2', 'status': 'working', 'title': 'Draft the newsletter'},
            {'id': 't3', 'status': 'suggested', 'title': 'Plan next week'},
            {'id': 't4', 'status': 'resolved', 'title': 'Send the invoice'},
          ],
        };
      case 'proactive.brief_today':
        return {
          'brief': {
            'content': {
              'day': 'Friday',
              'calendar': [
                {
                  'summary': 'Design sync',
                  'start': DateTime.now()
                      .add(const Duration(hours: 2))
                      .toUtc()
                      .toIso8601String(),
                },
              ],
              'needs_you': [
                {'subject': 'Arvand invoice', 'reason': 'due tomorrow'},
              ],
              'tasks': [
                {'subject': 'Weekly report is ready', 'reason': ''},
              ],
            },
          },
        };
      case 'governance.approval_list':
        return {
          'approvals': answered
              ? <Map<String, dynamic>>[]
              : [
                  {
                    'id': 'a1',
                    'summary': 'Send an email to Marco',
                    'agent_name': 'Ada',
                    'recipients': ['marco@example.com'],
                  },
                ],
        };
      case 'governance.approval_answer':
        answered = body['answer'] == 'once';
        return {
          'approval': {'status': 'approved'},
        };
    }
    return super.invokeAction(
      namespace,
      action,
      body: body,
      timeout: timeout,
      anonymous: anonymous,
    );
  }
}

Future<(_Node, TodayController)> pumpHero(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final node = _Node();
  final deps = AppDependencies.withService(node);
  final controller = TodayController(
    deps,
    refresh: const Duration(hours: 1),
  )..start(poll: false);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TodayHero(controller: controller, dependencies: deps),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return (node, controller);
}

void main() {
  testWidgets('the hero leads with the brief highlights and the counters', (
    tester,
  ) async {
    final (_, controller) = await pumpHero(tester);
    expect(find.text('Your day at a glance'), findsOneWidget);
    // Highlights from the brief: meeting, what needs the person, the day's task.
    expect(find.textContaining('1 meeting'), findsOneWidget);
    expect(find.textContaining('Arvand invoice'), findsOneWidget);
    expect(find.textContaining('Weekly report is ready'), findsOneWidget);
    // Counters: the approval and the input task need the person.
    expect(controller.needsYou, 2);
    expect(controller.working, 1);
    expect(controller.suggested, 1);
    expect(controller.done, 1);
    // The ring counts finished tasks of all of them.
    expect(find.text('1/5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what needs the person is listed first, approved in place', (
    tester,
  ) async {
    final (node, _) = await pumpHero(tester);
    expect(find.text('Send an email to Marco'), findsOneWidget);
    expect(find.text('Reply to Priya'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Answer'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(node.calls, contains('governance.approval_answer'));
    expect(node.bodies['governance.approval_answer']!['answer'], 'once');
    // The list reloads without the answered approval.
    expect(find.text('Send an email to Marco'), findsNothing);
  });

  testWidgets('the counters filter the list: working, suggested, done', (
    tester,
  ) async {
    final (node, _) = await pumpHero(tester);
    await tester.tap(find.text('Working'));
    await tester.pump();
    expect(find.text('Draft the newsletter'), findsOneWidget);
    expect(find.text('Reply to Priya'), findsNothing);

    await tester.tap(find.text('Suggested'));
    await tester.pump();
    expect(find.text('Plan next week'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(node.calls, contains('proactive.task_start'));
    expect(node.bodies['proactive.task_start']!['id'], 't3');

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(find.text('Send the invoice'), findsOneWidget);
    expect(find.text('Reopen'), findsOneWidget);
  });

  testWidgets('the footer leads to every task and the full brief', (
    tester,
  ) async {
    await pumpHero(tester);
    expect(find.text('All 5 tasks ›'), findsOneWidget);
    expect(find.text('Full brief ›'), findsOneWidget);
  });

  testWidgets('a node without the proactive namespace shows nothing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final deps = AppDependencies.withService(_NoProactive());
    final controller = TodayController(
      deps,
      refresh: const Duration(hours: 1),
    )..start(poll: false);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayHero(controller: controller, dependencies: deps),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Your day at a glance'), findsNothing);
  });

  testWidgets('with no tasks the task section is hidden', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final deps = AppDependencies.withService(_Empty());
    final controller = TodayController(
      deps,
      refresh: const Duration(hours: 1),
    )..start(poll: false);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TodayHero(controller: controller, dependencies: deps),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.textContaining('tasks ›'), findsNothing);
    expect(find.text('Nothing here right now.'), findsNothing);
    expect(find.text('All clear'), findsNothing);
    expect(find.text('Full brief ›'), findsOneWidget);
  });

  testWidgets('the strip shows the ring and what needs the person', (
    tester,
  ) async {
    final (_, controller) = await pumpHero(tester);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayStrip(controller: controller, onOpen: () => opened++),
        ),
      ),
    );
    expect(find.text('2 need you · 1 working'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    await tester.tap(find.text('Open'));
    expect(opened, 1);
  });

  testWidgets('the brief on the resting page is folded until opened', (
    tester,
  ) async {
    final (_, controller) = await pumpHero(tester);
    final deps = AppDependencies.withService(_Node());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TodayCollapsible(controller: controller, dependencies: deps),
          ),
        ),
      ),
    );
    await tester.pump();
    // One strip, no card, no tasks.
    expect(find.text('2 need you · 1 working'), findsOneWidget);
    expect(find.text('Reply to Priya'), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Reply to Priya'), findsOneWidget);
    expect(find.text('2 need you · 1 working'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('today-collapse')));
    await tester.pumpAndSettle();
    expect(find.text('Reply to Priya'), findsNothing);
    expect(find.text('2 need you · 1 working'), findsOneWidget);
  });
}

class _Empty extends FakeBuddyService {
  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async => switch ('$namespace.$action') {
        'proactive.tasks_list' => {'tasks': <Map<String, dynamic>>[]},
        'proactive.brief_today' => {
            'brief': {'day': 'Friday', 'content': {}},
          },
        'governance.approval_list' => {'approvals': <Map<String, dynamic>>[]},
        _ => super.invokeAction(namespace, action, body: body),
      };
}

class _NoProactive extends FakeBuddyService {
  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async => throw StateError('no $namespace namespace');
}
