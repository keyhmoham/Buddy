import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app/app.dart';
import 'src/app/router.dart';
import 'src/core/brand/brand.dart';
import 'src/core/platform/native_text_menu.dart';
import 'src/core/storage/legacy_name_migration.dart';
import 'src/design/tokens/app_icons.dart';
import 'src/shared/navigation/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await migrateLegacyAppName();
  await Brand.restore();
  // In a release build a widget that fails to build is drawn as a plain grey
  // box that can cover a whole message. Draw a small note in its place.
  if (kReleaseMode) {
    ErrorWidget.builder = (details) => const _BuildFailed();
  }
  // The app draws its own menus. On the web, keep the browser's right-click
  // menu from opening over any of it, except over a focused text field, where
  // the browser's menu is the one that can always paste.
  if (kIsWeb) {
    unawaited(BrowserContextMenu.disableContextMenu());
    installNativeTextMenu();
  }
  AppRoutes.current = const AppRouter();
  runApp(
    ProviderScope(
      // A failed read says so on its page, which offers to try again; nothing
      // is asked again behind the person's back.
      retry: (_, _) => null,
      child: const TootiApp(),
    ),
  );
}

/// Stands where a widget could not be built (release builds only).
class _BuildFailed extends StatelessWidget {
  const _BuildFailed();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.circleAlert, size: 14, color: Color(0xFF8A8A8A)),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                "This part couldn't be shown",
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF8A8A8A),
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
