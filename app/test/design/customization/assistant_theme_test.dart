import 'package:buddy/src/design/customization/app_style.dart';
import 'package:buddy/src/design/customization/assistant_theme.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack_codec.dart';
import 'package:buddy/src/design/customization/theme_pack_controller.dart';
import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/shared/agui/governance_cards.dart';
import 'package:buddy/src/shared/agui/surface.dart';
import 'package:buddy/src/shared/agui/surface_view.dart';
import 'package:buddy/src/shared/agui/theme_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AssistantTheme.fromBrief', () {
    test('builds a pack from colours and a style', () {
      final t = AssistantTheme.fromBrief({
        'name': 'Dusk',
        'accent': '#7C4DFF',
        'style': 'fluent',
        'mode': 'dark',
        'dark': {'background': '#101018', 'surface': '#1A1A26'},
      });
      expect(t.pack.meta.name, 'Dusk');
      expect(t.pack.id, startsWith('assistant.'));
      expect(t.mode, ThemeMode.dark);
      final style = ThemeResolver.resolve(t.pack, Brightness.dark);
      expect(style(ControlProps.tabs), TabsLook.underline);
      expect(t.pack.validate(), isNull);
      expect(style.palette.page, const Color(0xFF101018));
    });

    test('same brief gives the same theme id', () {
      final b = {'name': 'A', 'accent': '#112233'};
      expect(AssistantTheme.fromBrief(b).pack.id,
          AssistantTheme.fromBrief({...b}).pack.id);
    });

    test('never carries shell, ui or bridges', () {
      final t = AssistantTheme.fromBrief({
        'name': 'Sneaky',
        'accent': '#336699',
        'ui': {'surfaces': <dynamic>[]},
        'shell': {'home': {'phone_tabs': <dynamic>[]}},
        'bridges': {'x': 1},
      });
      final json = t.pack.toJson();
      expect(json.containsKey('ui'), isFalse);
      expect(json.containsKey('bridges'), isFalse);
      expect(t.pack.ui.isEmpty, isTrue);
      expect(t.pack.changes.all.keys.where((p) => p.startsWith('layout')), isEmpty);
    });

    test('unreadable page colours are corrected in both modes', () {
      // Black page in light mode and white page in dark mode would hide text.
      final t = AssistantTheme.fromBrief({
        'name': 'Trap',
        'accent': '#FFFFFF',
        'light': {'background': '#000000', 'surface': '#101010'},
        'dark': {'background': '#FFFFFF', 'surface': '#EEEEEE'},
      });
      expect(t.adjusted, isTrue);
      for (final b in Brightness.values) {
        final p = ThemeResolver.resolve(t.pack, b).palette;
        for (final ground in [p.page, p.card]) {
          expect(contrastRatio(p.ink, ground), greaterThanOrEqualTo(7));
          expect(contrastRatio(p.secondary, ground), greaterThanOrEqualTo(4.49));
          expect(contrastRatio(p.accentText, ground), greaterThanOrEqualTo(4.49));
        }
        expect(contrastRatio(p.accent, p.card), greaterThanOrEqualTo(2.99));
      }
    });

    test('translucent colours are made opaque', () {
      final t = AssistantTheme.fromBrief({
        'name': 'Glass',
        'accent': '#336699',
        'light': {'background': '#00FFFFFF'},
      });
      expect(ThemeResolver.resolve(t.pack, Brightness.light).palette.page.a, 1);
    });

    test('sets any prop of the design, inside the standards', () {
      final t = AssistantTheme.fromBrief({
        'name': 'Round',
        'accent': '#336699',
        'props': {'shape.card': 40, 'text.body': 9},
      });
      final style = ThemeResolver.resolve(t.pack, Brightness.light);
      expect(style(ShapeProps.card), 40);
      expect(style(TextProps.body), TextProps.body.range.min);
      expect(t.findings.single.name, 'text.body');
    });

    test('a prop that does not exist, or that only a person sets, is refused', () {
      for (final path in ['shape.nose', 'layout.home_tabs']) {
        expect(
          () => AssistantTheme.fromBrief({
            'name': 'x',
            'accent': '#336699',
            'props': {path: 1},
          }),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains(path),
            ),
          ),
        );
      }
    });

    test('bad input says what to fix', () {
      expect(() => AssistantTheme.fromBrief({'accent': '#fff000'}),
          throwsA(isA<FormatException>()));
      expect(() => AssistantTheme.fromBrief({'name': 'x'}),
          throwsA(isA<FormatException>()));
      expect(
          () => AssistantTheme.fromBrief({'name': 'x', 'accent': 'purple'}),
          throwsA(isA<FormatException>().having(
              (e) => e.message, 'message', contains('#RRGGBB'))));
      expect(
          () => AssistantTheme.fromBrief(
              {'name': 'x', 'accent': '#123456', 'style': 'wild'}),
          throwsA(isA<FormatException>()));
    });
  });

  group('Theme card', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<(ThemePackController, AppSettingsController)> pump(
      WidgetTester tester,
      Map<String, dynamic> props, {
      List<String>? calls,
    }) async {
      final packs = ThemePackController();
      final settings = AppSettingsController();
      await tester.pumpWidget(
        ThemePackScope(
          controller: packs,
          child: AppSettingsScope(
            controller: settings,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AgUiActions(
                    invoke: (ns, action, body) async {
                      calls?.add('$ns.$action');
                      if (action == 'create') return {'theme_id': 'th1'};
                      return {};
                    },
                    child: AgUiTheme(props: props),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return (packs, settings);
    }

    testWidgets('apply, undo, and the default look', (tester) async {
      final calls = <String>[];
      final (packs, settings) = await pump(tester, {
        'name': 'Dusk',
        'accent': '#7C4DFF',
        'mode': 'dark',
      }, calls: calls);
      final before = packs.pack.id;
      expect(find.text('Apply'), findsOneWidget);
      // Nothing changes until the person taps.
      expect(packs.pack.id, before);

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(packs.pack.id, startsWith('assistant.'));
      expect(packs.themeBotId, 'th1');
      expect(settings.themeMode, ThemeMode.dark);
      expect(calls, contains('themes.create'));
      expect(find.text('Applied'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(packs.pack.id, before);
      expect(settings.themeMode, ThemeMode.system);
      expect(find.text('Apply'), findsOneWidget);

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Default look'));
      await tester.pumpAndSettle();
      expect(packs.pack.id, DefaultThemePacks.defaultPackId);
      expect(settings.themeMode, ThemeMode.system);
    });

    testWidgets('switches to a built-in theme by id', (tester) async {
      final (packs, _) = await pump(tester, {'theme': DefaultThemePacks.kashiId});
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(packs.pack.id, DefaultThemePacks.kashiId);
    });

    testWidgets('a bad brief shows the reason and cannot be applied',
        (tester) async {
      final (packs, _) = await pump(tester, {'name': 'x', 'accent': 'nope'});
      expect(find.textContaining('#RRGGBB'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(packs.pack.id, DefaultThemePacks.defaultPackId);
    });

    testWidgets('is drawn from an agui surface root', (tester) async {
      final packs = ThemePackController();
      await tester.pumpWidget(ThemePackScope(
        controller: packs,
        child: AppSettingsScope(
          controller: AppSettingsController(),
          child: MaterialApp(
            home: Scaffold(
              body: AgUiSurfaceView(
                surface: AgUiSurface.fromJson({
                  'root': {
                    'c': 'Theme',
                    'p': {'name': 'Dusk', 'accent': '#7C4DFF'},
                  },
                }),
              ),
            ),
          ),
        ),
      ));
      expect(find.byType(AgUiTheme), findsOneWidget);
    });
  });
}
