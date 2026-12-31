import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/network/session_store.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/theme/app_settings.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/features/settings/presentation/settings_pane.dart';
import 'package:tooti/src/features/settings/presentation/settings_screen.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';
import 'package:tooti/src/shared/navigation/app_routes.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

void main() {
  testWidgets('the Messengers shortcut opens that page alone, with a Back that leaves it, on a wide screen too', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final d = TestApp(FakeTootiService());
    d.signIn(
      const Session(
        accountId: '00000000000000010000000000000001',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeTootiService.homeId,
      ),
    );
    await tester.pumpWidget(
      d.wrap(
        AppSettingsScope(
          controller: AppSettingsController(),
          child: MaterialApp(
            theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.light, accent: const Color(0xFF8B7BFF)),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen.page(SettingsPane.messengers))),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    // The section list of the whole Settings is not there; the page has a Back.
    expect(find.text('Appearance'), findsNothing);
    expect(find.byIcon(AppIcons.chevronBack), findsOneWidget);
    await tester.tap(find.byIcon(AppIcons.chevronBack));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('on a wide screen the Messengers shortcut slides in as a panel, not into the narrow chats column', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final d = TestApp(FakeTootiService());
    d.signIn(
      const Session(
        accountId: '00000000000000010000000000000001',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeTootiService.homeId,
      ),
    );
    await tester.pumpWidget(
      d.wrap(
        AppSettingsScope(
          controller: AppSettingsController(),
          child: MaterialApp(
            theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.light, accent: const Color(0xFF8B7BFF)),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => AppRoutes.current.open(context, AppPaths.messengers),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(SettingsScreen));
    expect(box.width, lessThanOrEqualTo(600));
    expect(box.right, 1600, reason: 'docked on the trailing edge');
    expect(tester.takeException(), isNull);
  });
}
