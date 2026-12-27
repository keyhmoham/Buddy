import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/data/providers.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/customization/theme_pack_controller.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';
import 'fakes.dart';

/// The app's real theme around [child], as `theme_matrix_audit_test` builds it:
/// a plain MaterialApp has a transparent bottom-sheet theme the app never uses
/// bare, so a test with one cannot see a sheet that forgot the app's chrome.
Widget themedHost(ThemePack pack, bool dark, Widget child, {FakeBuddyService? service}) {
  final settings = AppSettingsController()..themeMode = dark ? ThemeMode.dark : ThemeMode.light;
  final packs = ThemePackController()..pack = pack;
  settings.syncPaletteToPack(pack);
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [if (service != null) buddyServiceProvider.overrideWithValue(service)],
    child: AppSettingsScope(
      controller: settings,
      child: ThemePackScope(
        controller: packs,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.fromPack(pack, Brightness.light, accent: settings.accent, paletteId: settings.paletteId),
          darkTheme: AppTheme.fromPack(pack, Brightness.dark, accent: settings.accent, paletteId: settings.paletteId),
          themeMode: settings.themeMode,
          home: child is Scaffold ? child : Scaffold(body: child),
        ),
      ),
    ),
  );
}

List<ThemePack> get themePacks => DefaultThemePacks.all;

/// The app with a fake Decillion service and a fake messenger gateway.
TestApp fakeDeps({FakeMessengerApi? messenger, FakeAgentApi? agents, FakeBuddyService? svc}) {
  final service = svc ?? FakeBuddyService();
  final api = messenger ?? FakeMessengerApi();
  final d = TestApp(service, messengerApi: api, messengers: MessengerRepository(api), agents: agents ?? FakeAgentApi());
  d.signIn(
    const Session(
      accountId: '00000000000000010000000000000001',
      handle: 'test',
      token: 'x',
      privateKey: '',
      publicKey: '',
      homeSpaceId: FakeBuddyService.homeId,
    ),
  );
  return d;
}
