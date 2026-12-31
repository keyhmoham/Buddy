import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';
import 'package:tooti/src/features/auth/presentation/auth_card.dart';
import 'package:tooti/src/features/auth/presentation/auth_scene.dart';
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
    final tabs = find.byType(SegmentedTabBar), button = find.byType(AuthButton);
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

  testWidgets('the logo stands before the name of the chats page, on its start side', (tester) async {
    for (final (lang, title) in [('en', 'Chats'), ('fa', 'گفتگوها')]) {
      SharedPreferences.setMockInitialValues({'tooti.theme': '{"locale":"$lang"}'});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = TestApp(FakeTootiService())..signIn();
      await tester.pumpWidget(KeyedSubtree(key: ValueKey(lang), child: app.app));
      await tester.pumpAndSettle();
      final logo = tester.getCenter(find.byType(TootiLogo).first);
      final name = tester.getCenter(find.text(title).first);
      expect(logo.dy, moreOrLessEquals(name.dy, epsilon: 4), reason: lang);
      expect(logo.dx, lang == 'fa' ? greaterThan(name.dx) : lessThan(name.dx), reason: lang);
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
}
