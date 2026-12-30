// ignore_for_file: invalid_use_of_visible_for_testing_member
// End-to-end harness entrypoint: the real app on an in-memory fake backend,
// already signed in, so a browser test can walk every screen. Build with
//   flutter build web -t e2e/e2e_main.dart --no-web-resources-cdn
// and open it with ?lang=fa or ?lang=en (default: the browser's language).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/app/app.dart';
import 'package:tooti/src/app/router.dart';
import 'package:tooti/src/core/live/live_connection.dart';
import 'package:tooti/src/data/providers.dart';
import 'package:tooti/src/shared/navigation/app_routes.dart';

import '../test/fake_tooti_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final lang = Uri.base.queryParameters['lang'];
  final signedIn = Uri.base.queryParameters['auth'] != 'out';
  SharedPreferences.setMockInitialValues({
    if (signedIn)
      'tooti.session':
          '{"account_id":"00000000000000010000000000000001","handle":"test",'
          '"token":"x","private_key":"","public_key":"",'
          '"home_space_id":"00000000000000010000000000000002"}',
    if (lang != null) 'tooti.theme': '{"locale":"$lang"}',
  });
  AppRoutes.current = const AppRouter();
  runApp(
    ProviderScope(
      overrides: [
        tootiServiceProvider.overrideWithValue(FakeTootiService()),
        liveProvider.overrideWithValue(LiveConnection.still()),
        messengerApiProvider.overrideWithValue(null),
      ],
      child: const TootiApp(),
    ),
  );
}
