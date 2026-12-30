import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/l10n/l10n.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/core/network/api_client.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';
import 'package:tooti/src/features/assistant/presentation/tasks_panel.dart';
import 'package:tooti/src/features/assistant/presentation/today.dart';
import 'package:tooti/src/features/explore/presentation/explore_landing.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

/// A node with a task that needs the person, a working
/// one, a suggestion, a finished one, and a brief with a meeting.
class _Node extends FakeTootiService {
  final calls = <String>[];
  bool away = false;
  final bodies = <String, Map<String, dynamic>>{};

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
    if (away) throw const ApiException('NETWORK', 'away');
    bodies[key] = body;
    switch (key) {
      case 'proactive.tasks_list':
        return {
          'tasks': [
            {'id': 't1', 'status': 'needs_input', 'title': 'Reply to Priya', 'summary': 'Which price list?'},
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
                  'start': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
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
    }
    return super.invokeAction(namespace, action, body: body, timeout: timeout, anonymous: anonymous);
  }
}

/// The card of Explore over [node], loaded.
Future<TestApp> pumpCard(WidgetTester tester, FakeTootiService node, {Locale locale = const Locale('en')}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = TestApp(node);
  await tester.pumpWidget(
    app.wrap(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: TodayCard()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

/// The Today page over [node].
Future<void> pumpPage(WidgetTester tester, FakeTootiService node) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TestApp(node).wrap(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TasksPanel(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder tab(String name) =>
    find.descendant(of: find.byType(SegmentedTabBar), matching: find.textContaining(name, findRichText: true));

void main() {
  test('the day outlives a read that fails', () async {
    final node = _Node(), app = TestApp(node)..signIn();
    app.container.listen(todayProvider, (_, _) {});
    await pumpEventQueue();
    expect(app.read(todayProvider).tasks, hasLength(4));
    node.away = true;
    app.live.deliver(const LiveEvent('today'));
    await pumpEventQueue();
    expect(app.read(todayProvider).available, isTrue);
    expect(app.read(todayProvider).tasks, hasLength(4));
    expect(app.read(todayProvider).briefContent, isNotEmpty);
  });

  testWidgets('the card says how much waits, and opens the day', (tester) async {
    final app = await pumpCard(tester, _Node());
    final day = app.read(todayProvider);
    expect([for (final f in TodayFilter.values) day.count(f)], [1, 1, 1, 1]);
    expect(find.text('1 task is waiting for you'), findsOneWidget);
    // The ring counts finished tasks of all of them.
    expect(find.text('1/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-assistant')));
    await tester.pumpAndSettle();
    expect(find.byType(TasksPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the card changes when the node says the day did, and asks nothing before', (tester) async {
    final node = _Growing();
    final app = await pumpCard(tester, node);
    await tester.pump(const Duration(minutes: 10));
    expect(node.asked, 1);

    node.more = true;
    app.live.deliver(const LiveEvent('today'));
    await tester.pumpAndSettle();
    expect(node.asked, 2);
    expect(find.text('2 tasks are waiting for you'), findsOneWidget);
  });

  testWidgets('the card speaks Persian, digits too', (tester) async {
    await pumpCard(tester, _Node(), locale: const Locale('fa'));
    expect(find.text('۱ کار منتظر شماست'), findsOneWidget);
    expect(find.text('۱/۴'), findsOneWidget);
  });

  testWidgets('with nothing to do the card says so', (tester) async {
    await pumpCard(tester, _Empty());
    expect(find.text('Nothing is waiting for you'), findsOneWidget);
  });

  testWidgets('a node without the proactive namespace shows no card', (tester) async {
    await pumpCard(tester, _NoProactive());
    expect(find.byKey(const ValueKey('home-assistant')), findsNothing);
  });

  testWidgets('the day opens on what needs the person, answered in place', (tester) async {
    await pumpPage(tester, _Node());
    expect(find.text('Design sync'), findsOneWidget);
    expect(find.text('Reply to Priya'), findsOneWidget);
    expect(find.text('Answer'), findsOneWidget);
    // What the agents suggest is under it; the rest is behind its tab.
    expect(find.text('Plan next week'), findsOneWidget);
    expect(find.text('Draft the newsletter'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the tabs narrow the tasks: working, suggested, done', (tester) async {
    final node = _Node();
    await pumpPage(tester, node);
    await tester.tap(tab('Working'));
    await tester.pumpAndSettle();
    expect(find.text('Draft the newsletter'), findsOneWidget);
    expect(find.text('Reply to Priya'), findsNothing);

    await tester.tap(tab('Suggested'));
    await tester.pumpAndSettle();
    expect(find.text('Plan next week'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(node.calls, contains('proactive.task_start'));
    expect(node.bodies['proactive.task_start']!['id'], 't3');

    await tester.tap(tab('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Send the invoice'), findsOneWidget);
    expect(find.text('Reopen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

/// Its tasks change while the app is open.
class _Growing extends _Node {
  bool more = false;
  int asked = 0;

  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    final out = await super.invokeAction(namespace, action, body: body);
    if (action != 'tasks_list') return out;
    asked++;
    return {
      'tasks': [
        ...(out as Map)['tasks'] as List,
        if (more) {'id': 't9', 'status': 'needs_input', 'title': 'Sign the lease'},
      ],
    };
  }
}

class _Empty extends FakeTootiService {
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
      'brief': {'day': 'Friday', 'content': <String, dynamic>{}},
    },
    _ => super.invokeAction(namespace, action, body: body),
  };
}

class _NoProactive extends FakeTootiService {
  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async => throw StateError('no $namespace namespace');
}
