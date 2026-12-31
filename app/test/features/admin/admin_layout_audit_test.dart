import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/features/admin/presentation/admin_editors.dart';
import 'package:tooti/src/features/admin/presentation/admin_project_page.dart';
import 'package:tooti/src/features/admin/presentation/admin_screen.dart';
import 'package:tooti/src/features/admin/presentation/admin_user_page.dart';

import '../../support/test_app.dart';
import 'admin_fixtures.dart';

const pages = [
  'Overview',
  'Users',
  'Projects',
  'Agents',
  'Apps',
  'Talent',
  'Finance · Overview',
  'Finance · Purchases',
  'Finance · Payouts',
  'Providers',
  'Models',
  'Decision model',
  'Memory models',
  'Health',
  'Node · Host',
  'Node · Modules',
  'Node · Logs',
  'Sandboxes',
  'Storage',
  'Settings · Pricing',
  'Settings · Machine',
  'Settings · Agent instructions',
  'Settings · Categories',
];

const sizes = {'phone': Size(390, 844), 'tablet': Size(820, 1180), 'desktop': Size(1440, 900)};

/// Writes screenshots when ADMIN_SHOTS names a directory.
final shots = Platform.environment['ADMIN_SHOTS'];

String _idIn(String answer, String rows) => '${((adminFixtures()[answer] as Map)[rows] as List<Map>).first['id']}';

void main() {
  setUpAll(() async {
    if (shots != null) await loadFonts();
  });

  Future<List<String>> pumpPage(
    WidgetTester tester,
    Size size,
    String page,
    Map<String, dynamic> data, {
    String? shot,
    Future<void> Function()? interact,
    Widget home = const AdminScreen(),
  }) async {
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.toString();
      final culprit = RegExp(r'The relevant error-causing widget was:\s*\n\s*(.*)\n\s*(.*)').firstMatch(text);
      errors.add(
        '${details.exceptionAsString().split('\n').first}'
        '${culprit == null ? '' : ' @ ${culprit.group(1)} ${culprit.group(2)}'}',
      );
    };
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    try {
      await tester.pumpWidget(
        TestApp(AdminFakeService(data)).wrap(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
            home: home,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (page != 'Overview') {
        final state = tester.state(find.byType(AdminScreen)) as dynamic;
        state.navigateToLabel(page);
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (interact != null) await interact();
      if (shot != null && shots != null) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$shots/$shot.png')));
      }
    } finally {
      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = previous;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
    return errors;
  }

  for (final size in sizes.entries) {
    for (final page in pages) {
      testWidgets('${size.key} · $page renders without errors', (tester) async {
        final slug = page.replaceAll(RegExp(r'[^A-Za-z]+'), '_');
        final errors = await pumpPage(tester, size.value, page, adminFixtures(), shot: '${size.key}_$slug');
        expect(errors, isEmpty);
        final empty = await pumpPage(tester, size.value, page, const {});
        expect(empty, isEmpty, reason: 'empty backend responses');
      });
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// An action of a page: a button with its name, on a phone only its icon.
  Finder action(String name) => find.text(name).evaluate().isEmpty ? find.byTooltip(name) : find.text(name);

  for (final size in sizes.entries) {
    final dialogs = <String, (String, Future<void> Function(WidgetTester))>{
      'model editor': (
        'Models',
        (t) async {
          await t.tap(action('Add model'));
          await settle(t);
          expect(find.text('What this model is for'), findsOneWidget);
        },
      ),
      'provider editor': (
        'Providers',
        (t) async {
          await t.tap(action('Add provider'));
          await settle(t);
          expect(find.text('Add LLM provider'), findsOneWidget);
        },
      ),
    };
    for (final entry in dialogs.entries) {
      testWidgets('${size.key} · ${entry.key} renders without errors', (tester) async {
        final (page, open) = entry.value;
        final errors = await pumpPage(
          tester,
          size.value,
          page,
          adminFixtures(),
          shot: '${size.key}_dialog_${entry.key.replaceAll(' ', '_')}',
          interact: () => open(tester),
        );
        expect(errors, isEmpty);
      });
    }

    final details = <String, Widget Function()>{
      for (final tab in UserTab.values)
        'user, ${tab.name}': () => UserPage(id: _idIn('users.accounts_list', 'accounts'), tab: tab.name),
      for (final tab in ProjectTab.values)
        'project, ${tab.name}': () => ProjectPage(id: _idIn('spaces.space_list_all', 'spaces'), tab: tab.name),
    };
    for (final MapEntry(key: name, value: detail) in details.entries) {
      testWidgets('${size.key} · $name renders without errors', (tester) async {
        final errors = await pumpPage(
          tester,
          size.value,
          'Overview',
          adminFixtures(),
          home: detail(),
          shot: '${size.key}_${name.replaceAll(', ', '_')}',
          interact: () async => expect(find.byType(DetailFrame), findsOneWidget),
        );
        expect(errors, isEmpty);
      });
    }
  }

  testWidgets('settings pointing at a removed provider or model still render', (tester) async {
    final data = adminFixtures();
    data['llm.llm_decision_get'] = {
      ...data['llm.llm_decision_get'] as Map<String, dynamic>,
      'provider_id': 'prov-disabled',
      'model_id': 'gone-model',
      'providers': const <Map<String, dynamic>>[],
    };
    data['llm.llm_memory_get'] = {
      ...data['llm.llm_memory_get'] as Map<String, dynamic>,
      'chat_provider_id': 'prov-disabled',
      'chat_model_id': 'gone-model',
      'providers': const <Map<String, dynamic>>[],
    };
    data['finance.payouts_list'] = {
      'payouts': [
        {'id': 'p1', 'handle': '', 'amount': 1, 'status': 'pending'},
      ],
    };
    for (final page in ['Decision model', 'Memory models', 'Finance · Payouts']) {
      for (final size in sizes.values) {
        expect(await pumpPage(tester, size, page, data), isEmpty, reason: page);
      }
    }
  });

  testWidgets('leaving page search keeps the current page', (tester) async {
    await pumpPage(
      tester,
      sizes['desktop']!,
      'Health',
      adminFixtures(),
      interact: () async {
        await tester.tap(find.byTooltip('Search'));
        await settle(tester);
        await tester.tap(find.byIcon(AppIcons.chevronBack));
        await settle(tester);
        expect(find.text('Deployment checklist'), findsOneWidget);
      },
    );
  });

  testWidgets('Apps leaves out sandbox computers', (tester) async {
    await pumpPage(
      tester,
      sizes['desktop']!,
      'Apps',
      adminFixtures(),
      interact: () async {
        expect(find.text('Chart app'), findsOneWidget);
        expect(find.textContaining('sbx-'), findsNothing);
      },
    );
  });
}
