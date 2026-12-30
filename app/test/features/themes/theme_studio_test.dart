import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/design/customization/accents.dart';
import 'package:tooti/src/design/customization/app_style.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/customization/design_styles.dart';
import 'package:tooti/src/design/customization/props/props.dart';
import 'package:tooti/src/design/customization/theme_changes.dart';
import 'package:tooti/src/design/customization/theme_pack_codec.dart';
import 'package:tooti/src/design/theme/pack_switch.dart';
import 'package:tooti/src/design/widgets/app_sheet.dart';
import 'package:tooti/src/design/widgets/page_parts.dart';
import 'package:tooti/src/design/widgets/segmented_tab_bar.dart';
import 'package:tooti/src/design/widgets/soft_search_field.dart';
import 'package:tooti/src/features/themes/data/theme_draft_store.dart';
import 'package:tooti/src/features/themes/domain/studio_part.dart';
import 'package:tooti/src/features/themes/domain/studio_scope.dart';
import 'package:tooti/src/features/themes/domain/theme_dial.dart';
import 'package:tooti/src/features/themes/presentation/studio/feel_pad.dart';
import 'package:tooti/src/features/themes/presentation/studio/prop_editor.dart';
import 'package:tooti/src/features/themes/presentation/studio/studio_deck.dart';
import 'package:tooti/src/features/themes/presentation/studio/theme_studio_model.dart';
import 'package:tooti/src/features/themes/presentation/studio/theme_studio_screen.dart';

import '../messengers/themed.dart';

void main() {
  ThemeStudioModel model() => ThemeStudioModel(name: 'Mine', brightness: Brightness.light);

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
          expect(DesignStyles.of(name).at(Brightness.light, WindowKind.phone), contains(path));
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

  group('the way back', () {
    test('every change is a step, and a drag is one', () {
      final m = model();
      expect(m.canUndo, isFalse);
      m.set(ShapeProps.card, 12.0);
      for (final v in [20.0, 24.0, 30.0]) {
        m.set(SizeProps.avatar, v + 10, live: true);
      }
      m
        ..settle()
        ..set(SizeProps.avatar, 50.0, live: true);
      m.undo();
      expect(m.style(SizeProps.avatar), 40);
      m.undo();
      expect(m.style(SizeProps.avatar), SizeProps.avatar.standard);
      expect(m.style(ShapeProps.card), 12);
      m
        ..redo()
        ..redo();
      expect(m.style(SizeProps.avatar), 50);
      expect(m.canRedo, isFalse);
      m
        ..undo()
        ..set(ShapeProps.card, 8.0);
      expect(m.canRedo, isFalse, reason: 'another way was taken');
    });

    test('goes back to the theme it started from too', () {
      final m = model()..startFrom(DefaultThemePacks.fluent);
      expect(m.baseId, DefaultThemePacks.fluentId);
      expect(m.isAs(DefaultThemePacks.byId(DefaultThemePacks.fluentId)), isTrue);
      m.surprise();
      expect(m.isAs(DefaultThemePacks.byId(DefaultThemePacks.fluentId)), isFalse);
      m.undo();
      m.undo();
      expect(m.baseId, DefaultThemePacks.skyId);
      expect(m.draft.changes.isEmpty, isTrue);
    });
  });

  group('the dials', () {
    test('at rest they change nothing', () {
      for (final b in Brightness.values) {
        final style = ThemeResolver.standard(b);
        for (final d in ThemeDial.values) {
          expect(d.read(style), closeTo(d.rest, 1e-9), reason: '$d $b');
          expect(d.at(d.rest).values, everyElement(isNull), reason: d.name);
        }
      }
    });

    test('stay where they are put, and keep the standards anywhere', () {
      for (final d in ThemeDial.values) {
        for (var i = 0; i <= 20; i++) {
          final m = model()..turn({d: d.settle(i / 20)});
          expect(m.findings, isEmpty, reason: '${d.name} at $i');
          expect(d.read(m.style), closeTo(i / 20, .13), reason: '$d at $i');
        }
      }
    });
  });

  group('the colour', () {
    test('one of the shared accents is named and drawn in both lights', () {
      final m = model();
      expect(m.accentId, Accents.standard);
      for (final o in Accents.all) {
        m.useAccent(o);
        expect(m.accentId, o.id);
        expect(m.draft.accent, o.id);
        expect(m.findings, isEmpty, reason: o.id);
      }
    });

    test('in one light only it leaves the other alone', () {
      final m = model()
        ..scope = StudioScope.dark
        ..useAccent(Accents.byId('pink')!);
      expect(m.accentId, 'pink');
      m.scope = StudioScope.light;
      expect(m.accentId, Accents.standard);
    });

    test('a colour of their own is none of the shared ones', () {
      final m = model()..set(ColorProps.accent, const Color(0xFF123456));
      expect(m.accentId, isNull);
    });
  });

  test('a surprise is another look within the standards, in one step', () {
    for (var seed = 0; seed < 60; seed++) {
      final m = ThemeStudioModel(name: 'x', brightness: Brightness.light, random: Random(seed))..surprise();
      expect(m.accentId, isNot(Accents.standard));
      expect(m.findings, isEmpty, reason: 'seed $seed');
      expect(m.draft.validate(), isNull);
      m.undo();
      expect(m.draft.changes.isEmpty, isTrue);
      expect(m.canUndo, isFalse);
    }
  });

  test('every part of the picture has props, each once', () {
    for (final part in StudioPart.values) {
      expect(part.props, isNotEmpty);
      expect(part.props.toSet().length, part.props.length, reason: part.name);
    }
  });

  test('what was left unfinished is there again, until it is stored', () async {
    SharedPreferences.setMockInitialValues({});
    ThemeStudioModel kept() =>
        ThemeStudioModel(name: 'Evening', brightness: Brightness.light, store: const ThemeDraftStore());
    kept()
      ..set(ShapeProps.card, 9.0)
      ..dispose();
    await Future<void>.delayed(Duration.zero);
    final again = kept();
    await again.resume();
    expect(again.style(ShapeProps.card), 9);
    expect(again.name, 'Evening');
    expect(again.canUndo, isFalse);
    await again.done();
    again.dispose();
    final fresh = kept();
    await fresh.resume();
    expect(fresh.draft.changes.isEmpty, isTrue);
    fresh.dispose();
  });

  Future<void> open(WidgetTester tester, Size size) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A phone shows it in a bottom sheet.
    const studio = ThemeStudioScreen();
    await tester.pumpWidget(
      fakeDeps().wrap(
        themedHost(DefaultThemePacks.sky, false, size.width < 600 ? const AppSheetScope(child: studio) : studio),
      ),
    );
    await tester.pumpAndSettle();
  }

  ThemeStudioModel made(WidgetTester tester) => tester.widget<StudioDeck>(find.byType(StudioDeck)).model;

  for (final size in const [Size(360, 640), Size(390, 844), Size(1240, 900)]) {
    testWidgets('every prop can be seen and changed at ${size.width}', (tester) async {
      await open(tester, size);
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      ScrollPosition list() => tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.descendant(of: find.byType(StudioDeck), matching: find.byType(ListView)).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      for (final group in PropGroup.values) {
        tester.widget<ChoiceChips>(find.byType(ChoiceChips)).onSelected(group.index);
        await tester.pumpAndSettle();
        final wanted = {for (final p in Props.of(group)) p.path};
        final seen = <String>{};
        for (var i = 0; i < 160 && !seen.containsAll(wanted); i++) {
          seen.addAll([for (final e in tester.widgetList<PropEditor>(find.byType(PropEditor))) e.prop.path]);
          final at = list();
          at.jumpTo(min(at.pixels + 300, at.maxScrollExtent));
          await tester.pump();
        }
        expect(wanted.difference(seen), isEmpty, reason: group.name);
        list().jumpTo(0);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tools and pages of the picture fit at ${size.width}', (tester) async {
      await open(tester, size);
      for (final tab in ['Colour', 'Style', 'Feel']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
      for (final tip in ['One chat', 'Controls', 'Dark', 'Light']) {
        if (find.byTooltip(tip).evaluate().isEmpty) continue;
        await tester.tap(find.byTooltip(tip));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tip);
      }
    });
  }

  testWidgets('a tap on a part opens its props and changes that part', (tester) async {
    await open(tester, const Size(390, 844));
    final light = find.byKey(const ValueKey(('picture', Brightness.light)));
    await tester.tap(find.descendant(of: light, matching: find.byType(SoftSearchField)), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(made(tester).part, StudioPart.field);
    expect(find.text(StudioPart.field.label), findsOneWidget);
    expect(find.byKey(ValueKey(ControlProps.field.path)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('studio-part-close')));
    await tester.pumpAndSettle();
    expect(find.byType(FeelPad), findsOneWidget);
  });

  testWidgets('on a phone the picture scrolls away and leaves the tools the height', (tester) async {
    await open(tester, const Size(360, 640));
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('studio-split'));
    expect(handle.hitTestable(), findsOneWidget);
    await tester.dragFrom(const Offset(180, 560), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(handle.hitTestable(), findsNothing);
    expect(find.byType(SegmentedTabBar).hitTestable(), findsNothing);
    final lists = tester.renderObjectList<RenderBox>(find.byType(ListView));
    expect(lists.map((l) => l.size.height).reduce(max), greaterThan(500));
    expect(find.byTooltip('Undo').hitTestable(), findsOneWidget);
    expect(find.text('Save').hitTestable(), findsOneWidget);
    await tester.dragFrom(const Offset(180, 200), const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(handle.hitTestable(), findsOneWidget);
  });

  testWidgets('a swipe over the picture goes on to the tools', (tester) async {
    await open(tester, const Size(360, 640));
    final bar = find.byType(SegmentedTabBar).last;
    final before = tester.getTopLeft(bar).dy;
    for (var i = 0; i < 4; i++) {
      await tester.dragFrom(const Offset(60, 240), const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    expect(tester.getTopLeft(bar).dy, lessThan(before - 100));
  });

  testWidgets('one drag on the pad moves corners and space, in one step', (tester) async {
    await open(tester, const Size(390, 844));
    final m = made(tester);
    final pad = tester.getRect(find.byKey(const ValueKey('feel-pad')));
    final finger = await tester.startGesture(pad.center);
    await finger.moveTo(pad.topLeft + const Offset(24, 24));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(m.style(ShapeProps.card), lessThan(4));
    expect(m.style(SpaceProps.scale), greaterThan(1.3));
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(m.draft.changes.isEmpty, isTrue);
  });

  testWidgets('the handle moves between light and dark', (tester) async {
    await open(tester, const Size(390, 844));
    double at() => tester.getCenter(find.byKey(const ValueKey('studio-split'))).dx;
    final before = at();
    await tester.drag(find.byKey(const ValueKey('studio-split')), const Offset(-90, 0));
    await tester.pumpAndSettle();
    expect(at(), lessThan(before - 40));
  });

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
          builder: (_, _) => PropEditor(model: m, prop: prop),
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
    await tester.pumpWidget(themedHost(DefaultThemePacks.sky, false, PropEditor(model: m, prop: ShapeProps.card)));
    await tester.tap(find.byTooltip('What is allowed'));
    await tester.pumpAndSettle();
    expect(find.text(ShapeProps.card.rule.why), findsOneWidget);
    expect(find.text(ShapeProps.card.rule.source.title), findsOneWidget);
    expect(find.textContaining('From 0 to'), findsOneWidget);
  });
}
