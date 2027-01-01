import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/app/app_shell.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';
import 'package:tooti/src/design/widgets/page_parts.dart';
import 'package:tooti/src/features/auth/presentation/auth_scene.dart';
import 'package:tooti/src/features/feed/presentation/home_tab_bar.dart';
import 'package:tooti/src/shared/brand/app_brand.dart';
import 'package:tooti/src/shared/brand/tooti_parrot.dart';

import '../../fake_tooti_service.dart';
import '../../support/find_parts.dart';
import '../../support/test_app.dart';

void main() {
  group('the parrot of the sign-in page', () {
    TootiParrot parrot(WidgetTester tester) => tester.widget(find.byType(TootiParrot));
    String said(WidgetTester tester) => tester.widget<ParrotWords>(find.byType(ParrotWords)).words;

    for (final (name, size) in [('phone', const Size(390, 844)), ('desktop', const Size(1440, 900))]) {
      testWidgets('$name: repeats the name, and does not look at the password or say it', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(TestApp(FakeTootiService()).app);
        await tester.pumpAndSettle();
        expect(parrot(tester).hides, isFalse);

        await tester.enterText(fieldNamed('Handle or email'), 'ada@example.com');
        await tester.pumpAndSettle();
        expect(said(tester), contains('ada'));
        expect(said(tester), isNot(contains('example')));

        await tester.enterText(fieldNamed('Password'), 'open sesame');
        await tester.pumpAndSettle();
        expect(parrot(tester).hides, isTrue);
        expect(said(tester), isNot(contains('sesame')));

        await tester.showKeyboard(fieldNamed('Handle or email'));
        await tester.pumpAndSettle();
        expect(parrot(tester).hides, isFalse);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('makes room for the keyboard', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TestApp(FakeTootiService()).app);
      await tester.pumpAndSettle();
      final before = parrot(tester).size;
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.pumpAndSettle();
      expect(parrot(tester).size, lessThan(before));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the card has a half for each way in, and names the forgotten password only where there is one', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'tooti.theme': '{"locale":"en"}'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TestApp(FakeTootiService()).app);
    await tester.pumpAndSettle();
    final tabs = find.byType(SegmentedTabBar), button = find.byType(WideButton);
    double middle(String label) => tester.getCenter(find.descendant(of: tabs, matching: find.text(label))).dx;
    final bar = tester.getRect(tabs);
    expect(middle('Log in') - bar.left, moreOrLessEquals(bar.right - middle('Create account'), epsilon: 1));
    expect(find.descendant(of: button, matching: find.text('Log in')), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);

    await tester.tap(find.descendant(of: tabs, matching: find.text('Create account')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: button, matching: find.text('Create account')), findsOneWidget);
    expect(find.text('Forgot password?'), findsNothing);
    expect(find.text('Verify email'), findsOneWidget);
  });

  testWidgets('the logo stands before the name of every tab of home, on its start side', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (lang, titles) in [
      ('en', ['Chats', 'Explore', 'You']),
      ('fa', ['گفتگوها', 'کاوش', 'شما']),
    ]) {
      for (final size in const [Size(390, 844), Size(1280, 800)]) {
        final where = '$lang ${size.width}';
        SharedPreferences.setMockInitialValues({'tooti.theme': '{"locale":"$lang"}'});
        tester.view.physicalSize = size;
        final app = TestApp(FakeTootiService())..signIn();
        await tester.pumpWidget(KeyedSubtree(key: ValueKey(where), child: app.app));
        await tester.pumpAndSettle();
        final tabs = find.byType(size.width < 600 ? HomeTabBar : AppRail);
        for (final title in titles) {
          await tester.tap(find.descendant(of: tabs, matching: find.text(title)));
          await tester.pumpAndSettle();
          final top = find.widgetWithText(PageTop, title);
          expect(top, findsOneWidget, reason: '$where $title');
          final logo = tester.getCenter(find.descendant(of: top, matching: find.byType(TootiLogo)));
          final name = tester.getCenter(find.descendant(of: top, matching: find.text(title)));
          expect(logo.dy, moreOrLessEquals(name.dy, epsilon: 4), reason: '$where $title');
          expect(logo.dx, lang == 'fa' ? greaterThan(name.dx) : lessThan(name.dx), reason: '$where $title');
        }
      }
    }
  });

  // The page before the app, the app and the launch screens are one colour, or the start flickers.
  test('every launch screen has the page colours of the app', () {
    String read(String path) => File(path).readAsStringSync().toLowerCase();
    const light = '#f3f3f5', dark = '#0d1012';
    const res = 'android/app/src/main/res';
    for (final (brightness, hex) in [(Brightness.light, light), (Brightness.dark, dark)]) {
      final page = AppTheme.fromPack(DefaultThemePacks.defaultPack, brightness).scaffoldBackgroundColor;
      expect('#${page.toARGB32().toRadixString(16).substring(2)}', hex);
    }
    expect(read('$res/values/colors.xml'), contains(light));
    expect(read('$res/values-night/colors.xml'), contains(dark));
    expect(read('web/index.html'), allOf(contains("'$light'"), contains("'$dark'")));
    expect(read('web/manifest.json'), contains('"background_color": "$light"'));
  });

  // In an installed Android app Chrome paints the system navigation bar in the manifest's theme_color: one fixed
  // colour for every theme, light and dark. Without it the bar follows the phone. The status bar is not affected,
  // it follows the theme-color tag (core/platform/browser_chrome_web.dart).
  test('the installed app fixes no colour on the system navigation bar', () {
    final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    expect(manifest.containsKey('theme_color'), isFalse);
  });
}
