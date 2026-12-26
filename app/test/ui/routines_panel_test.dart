// Layout of the routines panel: refresh in the header, filters first, one add
// button (centered while there are no routines). Set ROUTINES_SHOTS to a
// directory to also write Persian phone screenshots.
import 'dart:io';

import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/core/l10n/l10n.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/features/routines/presentation/routines_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_buddy_service.dart';
import '../features/admin/admin_fixtures.dart' show loadFonts;
import 'package:buddy/src/design/customization/default_theme_packs.dart';

final _shots = Platform.environment['ROUTINES_SHOTS'];

class _Fake extends FakeBuddyService {
  _Fake(this.mode);
  final String mode; // empty | some | error
  @override
  Future<List<Map<String, dynamic>>> fetchRoutines(
    String spaceId, {
    String roomId = '',
  }) async {
    if (mode == 'error') throw Exception('offline');
    if (mode == 'empty') return [];
    return [
      {
        'id': 'r1',
        'name': 'Morning report',
        'task': 'Summarise overnight activity',
        'type': 'periodic',
        'status': 'active',
        'next_run_at': DateTime.now()
            .add(const Duration(hours: 3))
            .toUtc()
            .toIso8601String(),
      },
      {
        'id': 'r2',
        'name': 'Weekly cleanup',
        'task': 'Archive old threads',
        'type': 'periodic',
        'status': 'paused',
      },
    ];
  }
}

void main() {
  setUpAll(() async {
    await loadFonts();
    if (_shots != null) {
      final l = FontLoader('Vazirmatn');
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
        final b = File('assets/fonts/Vazirmatn-$w.ttf').readAsBytesSync();
        l.addFont(Future.value(ByteData.view(b.buffer)));
      }
      await l.load();
    }
  });

  Future<void> pumpPanel(WidgetTester t, String mode, {bool fa = false}) async {
    final d = AppDependencies.withService(_Fake(mode));
    d.sessionController.setSession(
      const Session(
        accountId: 'me',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeBuddyService.homeId,
      ),
    );
    t.view.physicalSize = const Size(390, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: AppSettingsScope(
          controller: AppSettingsController(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: fa ? AppLocales.persian : null,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)).copyWith(
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  textStyle: TextStyle(
                    fontFamily: fa ? 'Vazirmatn' : null,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              textTheme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)).textTheme.apply(fontFamily: fa ? 'Vazirmatn' : null),
            ),
            home: Scaffold(
              body: RoutinesPanel(
                dependencies: d,
                spaceId: FakeBuddyService.atlasId,
                roomId: 'room-1',
                roomName: 'General',
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (_shots == null) return;
    await expectLater(
      find.byKey(const ValueKey('shot')),
      matchesGoldenFile(Uri.file('$_shots/$name.png')),
    );
  }

  testWidgets('no routines: one centered add button, no filters', (t) async {
    await pumpPanel(t, 'empty');
    expect(find.text('Create first routine'), findsOneWidget);
    expect(find.text('New routine'), findsNothing);
    expect(find.text('All'), findsNothing);
    await pumpPanel(t, 'empty', fa: true);
    await shot(t, 'routines_fa_empty');
  });

  testWidgets('routines: filters above the add button', (t) async {
    await pumpPanel(t, 'some');
    expect(find.text('Create first routine'), findsNothing);
    expect(find.byTooltip('New routine'), findsOneWidget);
    final tabsY = t.getTopLeft(find.textContaining('All')).dy;
    final addY = t.getTopLeft(find.byTooltip('New routine')).dy;
    expect(addY, lessThan(tabsY));
    expect(t.getTopLeft(find.byIcon(AppIcons.bellRing)).dy, greaterThan(t.getTopLeft(find.text('Weekly cleanup')).dy));
    expect(find.byIcon(AppIcons.refreshCw), findsOneWidget);
    await pumpPanel(t, 'some', fa: true);
    await shot(t, 'routines_fa_list');
  });

  testWidgets('failed load: error with retry, no add button', (t) async {
    await pumpPanel(t, 'error');
    expect(find.text('Could not load routines'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('New routine'), findsNothing);
    expect(find.text('Create first routine'), findsNothing);
    await pumpPanel(t, 'error', fa: true);
    await shot(t, 'routines_fa_error');
  });
}
