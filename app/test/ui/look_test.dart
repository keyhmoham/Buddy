import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/customization/accents.dart';
import 'package:tooti/src/design/customization/app_style.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/customization/props/props.dart';
import 'package:tooti/src/design/customization/theme_pack.dart';
import 'package:tooti/src/design/standards/contrast.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/theme/light.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/design/widgets/app_text_field.dart';
import 'package:tooti/src/design/widgets/page_parts.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';

/// The rules under "What makes it beautiful" in docs/design-rules.md.
void main() {
  Future<void> show(WidgetTester tester, Widget child, {ThemePack? pack, bool dark = false}) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromPack(pack ?? DefaultThemePacks.defaultPack, dark ? Brightness.dark : Brightness.light),
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool lit(WidgetTester tester, Finder button) =>
      find.descendant(of: button, matching: find.byType(Ink)).evaluate().isNotEmpty;

  test('the words on the main button can be read along its whole run', () {
    for (final pack in DefaultThemePacks.all) {
      for (final accent in Accents.all) {
        for (final b in Brightness.values) {
          final style = ThemeResolver.resolve(pack, b, palette: accent);
          final fill = style.mainFill;
          expect(fill == null, style(SurfaceProps.light) == 0, reason: pack.id);
          if (fill == null) continue;
          for (var i = 0; i <= 10; i++) {
            final ground = Color.lerp(fill.colors.first, fill.colors.last, i / 10)!;
            expect(
              contrastRatio(ground, style.palette.onUnread),
              greaterThanOrEqualTo(style(ColorProps.textContrast) - .02),
              reason: '${pack.id} ${accent.id} $b at $i',
            );
          }
        }
      }
    }
  });

  testWidgets('only the main button is lit', (tester) async {
    for (final dark in [false, true]) {
      await show(
        tester,
        dark: dark,
        Column(
          children: [
            FilledButton(key: const ValueKey('main'), onPressed: () {}, child: const Text('Save')),
            FilledButton(key: const ValueKey('waiting'), onPressed: null, child: const Text('Save')),
            FilledButton.tonal(key: const ValueKey('second'), onPressed: () {}, child: const Text('Later')),
            WideButton(key: const ValueKey('wide'), label: 'Continue', onPressed: () {}),
            WideButton(key: const ValueKey('quiet'), label: 'Not now', quiet: true, onPressed: () {}),
            WideButton(key: const ValueKey('danger'), label: 'Delete', danger: true, onPressed: () {}),
            IconButton.filled(key: const ValueKey('send'), onPressed: () {}, icon: const Icon(AppIcons.send)),
            IconButton(key: const ValueKey('plain'), onPressed: () {}, icon: const Icon(AppIcons.send)),
          ],
        ),
      );
      for (final (key, on) in [
        ('main', true),
        ('waiting', false),
        ('second', false),
        ('wide', true),
        ('quiet', false),
        ('danger', false),
        ('send', true),
        ('plain', false),
      ]) {
        expect(lit(tester, find.byKey(ValueKey(key))), on, reason: '$key, dark: $dark');
      }
    }
    await show(
      tester,
      pack: DefaultThemePacks.neoBrutal,
      FilledButton(key: const ValueKey('flat'), onPressed: () {}, child: const Text('Save')),
    );
    expect(lit(tester, find.byKey(const ValueKey('flat'))), isFalse);
  });

  testWidgets('the mark of the tabs slides to the chosen one', (tester) async {
    await show(tester, const SegmentedTabBar(labels: ['One', 'Two', 'Three']));
    final row = find.descendant(
      of: find.byType(SegmentedTabBar),
      matching: find.byWidgetPredicate((w) => w is MultiChildRenderObjectWidget && '$w'.startsWith('_ShareRow')),
    );
    double mark() {
      double? left;
      expect(
        tester.renderObject(row),
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          left = (arguments[0] as RRect).left;
          return true;
        }),
      );
      return left!;
    }

    final from = mark();
    await tester.tap(find.text('Three'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final between = mark();
    await tester.pumpAndSettle();
    final to = mark();
    expect(between, allOf(greaterThan(from), lessThan(to)));
  });

  testWidgets('a field of a known kind has its sign, any other has none', (tester) async {
    await show(
      tester,
      const Column(
        children: [
          AppTextField(label: 'Email', keyboard: TextInputType.emailAddress),
          AppTextField(label: 'Password', obscure: true),
          AppTextField(label: 'Address', keyboard: TextInputType.url),
          AppTextField(label: 'Title'),
          AppTextField(label: 'Handle', icon: AppIcons.at),
        ],
      ),
    );
    for (final (label, sign) in [
      ('Email', AppIcons.mail),
      ('Password', AppIcons.lock),
      ('Address', AppIcons.link),
      ('Handle', AppIcons.at),
      ('Title', null),
    ]) {
      final field = find.ancestor(of: find.text(label), matching: find.byType(AppTextField));
      final icon = find.descendant(
        of: field,
        matching: find.byWidgetPredicate((w) => w is Icon && w.icon != AppIcons.eye),
      );
      expect([for (final e in icon.evaluate()) (e.widget as Icon).icon], [?sign], reason: label);
    }
  });

  test('a page has one lit card, and leaves the main button to the theme', () {
    // A mini app brings its own colour, and a call has red and green.
    const except = ['mini_app/mini_app_page.dart', 'calls/presentation/call_page.dart'];
    final many = <String>[], own = <String>[];
    for (final f in Directory('lib/src').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || !RegExp('/(features|shared)/').hasMatch(f.path)) continue;
      final text = f.readAsStringSync();
      if (RegExp(r'\blit: true').allMatches(text).length > 1) many.add(f.path);
      for (final m in RegExp(r'FilledButton\.styleFrom\(([^;]{0,400}?)\)').allMatches(text)) {
        final fill = RegExp(r'backgroundColor:([^,]*)').firstMatch(m[1]!)?[1] ?? '';
        if (fill.isNotEmpty && !except.any(f.path.endsWith) && !RegExp('error|danger').hasMatch(fill))
          own.add('${f.path} $fill');
      }
    }
    expect(many, isEmpty, reason: 'when everything stands out, nothing does');
    expect(own, isEmpty, reason: 'use FilledButton as it is, or WideButton');
  });
}
