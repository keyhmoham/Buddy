import 'dart:math';

import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/design_styles.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_changes.dart';
import 'package:buddy/src/design/theme/pack_switch.dart';
import 'package:buddy/src/features/themes/presentation/prop_editor.dart';
import 'package:buddy/src/features/themes/presentation/theme_studio_model.dart';
import 'package:buddy/src/features/themes/presentation/theme_studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../messengers/themed.dart';

void main() {
  ThemeStudioModel model() =>
      ThemeStudioModel(name: 'Mine', brightness: Brightness.light);

  group('the theme being made', () {
    test('starts as the design of the app and changes nothing', () {
      final m = model();
      expect(m.baseId, DefaultThemePacks.defaultPack.id);
      expect(m.findings, isEmpty);
      expect(m.style(ShapeProps.card), ShapeProps.card.standard);
      expect(m.changes(ShapeProps.card), isFalse);
    });

    test('a change counts where it was made, and can be taken back', () {
      final m = model()..scope = StudioScope.dark;
      final before = m.style(ShapeProps.card);
      m.set(ShapeProps.card, 12.0);
      expect(m.style(ShapeProps.card), 12);
      m.scope = StudioScope.light;
      expect(m.style(ShapeProps.card), before);
      expect(m.changes(ShapeProps.card), isFalse);
      m
        ..scope = StudioScope.dark
        ..reset(ShapeProps.card);
      expect(m.style(ShapeProps.card), before);
      expect(m.draft.changes.dark, isEmpty);
    });

    test('says what the standards changed', () {
      final m = model()
        ..set(ColorProps.ink, const Color(0xFFF2F2F2))
        ..set(ColorProps.page, const Color(0xFFFFFFFF));
      expect(m.findings.map((f) => f.name), contains(ColorProps.ink.path));
      expect(m.findings.map((f) => f.name).toSet().length, m.findings.length);
    });

    test('a design language changes the shapes and leaves the colours', () {
      for (final name in DesignStyles.names) {
        final m = model()
          ..set(ColorProps.accent, const Color(0xFF7A3E9D))
          ..useStyle(name);
        expect(m.style(ColorProps.accent), const Color(0xFF7A3E9D));
        final at = m.draft.changes.at(Brightness.light, WindowKind.phone);
        for (final path in at.keys.where(DesignStyles.isShape)) {
          expect(
            DesignStyles.of(name).at(Brightness.light, WindowKind.phone),
            contains(path),
          );
        }
      }
    });

    test('its file makes the same theme again', () {
      final m = model()
        ..set(ShapeProps.card, 14.0)
        ..scope = StudioScope.phone
        ..set(SpaceProps.page, 20.0);
      final file = m.json;
      final other = model();
      expect(other.loadJson(file), isTrue);
      expect(other.json, file);
      expect(other.style(ShapeProps.card), 14);
      expect(other.error, isNull);
    });

    test('a file that is no theme is turned down with a reason', () {
      final m = model()..set(ShapeProps.card, 14.0);
      expect(m.loadJson('{"meta":'), isFalse);
      expect(m.error, isNotNull);
      expect(m.style(ShapeProps.card), 14, reason: 'the draft is kept');
    });

    test('finished it has the name and an id of its own', () {
      final pack = (model()..name = '  Evening ').finished()!;
      expect(pack.meta.name, 'Evening');
      expect(pack.id, startsWith('user.'));
      expect(pack.validate(), isNull);
    });
  });

  for (final size in const [Size(390, 844), Size(1200, 900)]) {
    testWidgets('every prop can be seen and changed at ${size.width}', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        themedHost(
          DefaultThemePacks.sky,
          false,
          ThemeStudioScreen(dependencies: fakeDeps()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();

      final seen = <String>{};
      ScrollPosition list() => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ).first,
          )
          .position;
      for (final group in PropGroup.values) {
        final chip = find.widgetWithText(ChoiceChip, group.label);
        await tester.tap(chip.first);
        await tester.pumpAndSettle();
        final wanted = {for (final p in Props.of(group)) p.path};
        for (var i = 0; i < 120 && !seen.containsAll(wanted); i++) {
          seen.addAll([
            for (final e in tester.widgetList<PropEditor>(
              find.byType(PropEditor),
            ))
              e.prop.path,
          ]);
          final at = list();
          at.jumpTo(min(at.pixels + 400, at.maxScrollExtent));
          await tester.pump();
        }
        expect(wanted.difference(seen), isEmpty, reason: group.name);
        list().jumpTo(0);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a switch in the studio changes the theme', (tester) async {
    final m = model();
    addTearDown(m.dispose);
    final prop = Props.all.whereType<FlagProp>().first;
    await tester.pumpWidget(
      themedHost(
        DefaultThemePacks.sky,
        false,
        ListenableBuilder(
          listenable: m,
          builder: (_, __) => PropEditor(model: m, prop: prop),
        ),
      ),
    );
    final before = m.style(prop);
    await tester.tap(find.byType(PackSwitch));
    await tester.pumpAndSettle();
    expect(m.style(prop), !before);
    expect(m.changes(prop), isTrue);
    await tester.tap(find.byTooltip('Reset'));
    await tester.pumpAndSettle();
    expect(m.style(prop), before);
  });

  testWidgets('says what is allowed and where that is written', (tester) async {
    final m = model();
    addTearDown(m.dispose);
    await tester.pumpWidget(
      themedHost(
        DefaultThemePacks.sky,
        false,
        PropEditor(model: m, prop: ShapeProps.card),
      ),
    );
    await tester.tap(find.byTooltip('What is allowed'));
    await tester.pumpAndSettle();
    expect(find.text(ShapeProps.card.rule.why), findsOneWidget);
    expect(find.text(ShapeProps.card.rule.source.title), findsOneWidget);
    expect(find.textContaining('From 0 to'), findsOneWidget);
  });
}
