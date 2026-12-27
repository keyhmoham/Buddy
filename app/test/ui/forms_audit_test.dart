import 'dart:io';

import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/domain/models/llm_provider.dart';
import 'package:buddy/src/features/account/domain/account_area.dart';
import 'package:buddy/src/features/account/presentation/account_forms.dart';
import 'package:buddy/src/features/account/presentation/account_panel.dart';
import 'package:buddy/src/features/agents/presentation/agent_create_form.dart';
import 'package:buddy/src/features/routines/presentation/routines_panel.dart';
import 'package:buddy/src/features/store/presentation/market_screen.dart';
import 'package:buddy/src/shared/widgets/backend_action_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_buddy_service.dart';
import '../features/admin/admin_fixtures.dart' show loadFonts;
import '../support/test_app.dart';

/// Opens each form outside the admin console at phone and desktop sizes,
/// fails on layout errors, and writes screenshots when UI_SHOTS is set.
final shots = Platform.environment['UI_SHOTS'];

const sizes = {'phone': Size(390, 844), 'desktop': Size(1280, 900)};

const _provider = LlmProvider(
  id: 'p-openai',
  name: 'OpenAI',
  kind: 'openai',
  baseUrl: '',
  isDefault: true,
  hasKey: true,
  keyPreview: 'sk-…',
  models: [
    LlmModel(id: 'gpt-5.4', inputPrice: 1000, outputPrice: 4000),
    LlmModel(id: 'gpt-5.4-mini', inputPrice: 100, outputPrice: 400),
  ],
);

class _Catalog extends FakeBuddyService {
  @override
  Future<List<LlmProvider>> fetchLlmCatalog() async => const [_provider];
}

class _NoRoutinesService extends FakeBuddyService {
  @override
  Future<List<Map<String, dynamic>>> fetchRoutines(
    String spaceId, {
    String roomId = '',
  }) async => [];
}

void main() {
  setUpAll(() async {
    if (shots != null) await loadFonts();
  });

  TestApp deps([FakeBuddyService? service]) {
    final d = TestApp(service ?? _Catalog());
    d.signIn(
      const Session(
        accountId: 'me',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeBuddyService.homeId,
      ),
    );
    return d;
  }

  final forms =
      <
        String,
        (Widget Function(), Future<void> Function(WidgetTester))
      >{
        'agent_create': (
          () => Builder(
            builder: (context) => FilledButton(
              onPressed: () => showCreateBotForm(context),
              child: const Text('open'),
            ),
          ),
          (t) => t.tap(find.text('open')),
        ),
        'routine_new': (
          () => const RoutinesPanel(
            spaceId: FakeBuddyService.atlasId,
            roomId: 'room-1',
            roomName: 'General',
          ),
          (t) => t.tap(find.text('Create first routine')),
        ),
        'market_publish': (
          () => const MarketScreen(),
          (t) async {
            await t.tap(find.byTooltip('Create'));
            await t.pumpAndSettle();
            await t.tap(find.text('Publish'));
          },
        ),
        'wallet_add_credits': (
          () => const AccountPanel(area: AccountArea.wallet),
          (t) => t.tap(find.text('Add credits')),
        ),
        'payout_request': (
          () => Builder(
            builder: (context) => FilledButton(
              onPressed: () => showAccountActionForm(
                context,
                namespace: 'finance',
                action: 'payout_request',
                initialBody: const {'_available': 25000000},
              ),
              child: const Text('open'),
            ),
          ),
          (t) => t.tap(find.text('open')),
        ),
        'generic_routine': (
          () => Builder(
            builder: (context) => FilledButton(
              onPressed: () => showBackendActionForm(
                context,
                namespace: 'routines',
                action: 'create',
                initialBody: const {'space': 'space-1'},
              ),
              child: const Text('open'),
            ),
          ),
          (t) => t.tap(find.text('open')),
        ),
      };

  for (final size in sizes.entries) {
    for (final form in forms.entries) {
      testWidgets('${size.key} · ${form.key}', (tester) async {
        final errors = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final where = RegExp(r'file:///\S+')
              .allMatches(details.toString())
              .map((m) => m.group(0)!.split('/lib/').last)
              .take(2)
              .join(' < ');
          errors.add(
            '${details.exceptionAsString().split('\n').first} @ $where',
          );
        };
        tester.view.physicalSize = size.value;
        tester.view.devicePixelRatio = 1;
        try {
          await tester.pumpWidget(
            deps(form.key == 'routine_new' ? _NoRoutinesService() : null).wrap(AppSettingsScope(
              controller: AppSettingsController(),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
                home: Scaffold(
                  body: Center(
                    child: form.value.$1(),
                  ),
                ),
              ),
            )),
          );
          await tester.pumpAndSettle();
          await form.value.$2(tester);
          await tester.pumpAndSettle();
          if (shots != null) {
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                Uri.file('$shots/form_${size.key}_${form.key}.png'),
              ),
            );
          }
        } finally {
          await tester.pumpWidget(const SizedBox());
          FlutterError.onError = previous;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
        expect(errors, isEmpty);
      });
    }
  }
}
