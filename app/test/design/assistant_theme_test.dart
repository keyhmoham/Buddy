import 'package:buddy/src/shared/agui/surface.dart';
import 'package:buddy/src/shared/agui/surface_view.dart';
import 'package:buddy/src/shared/agui/theme_card.dart';
import 'package:buddy/src/design/customization/shell_layout.dart';
import 'package:buddy/src/shared/agui/governance_cards.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/customization/assistant_theme.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/customization/theme_pack_controller.dart';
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
      expect(t.pack.language.id, 'fluent');
      expect(t.pack.validate(), isNull);
      expect(t.pack.tokens.dark.scaffold, const Color(0xFF101018));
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
        'ui': {'surfaces': []},
        'shell': {'home': {'phone_tabs': []}},
        'bridges': {'x': 1},
      });
      final json = t.pack.toJson();
      expect(json.containsKey('ui'), isFalse);
      expect(json.containsKey('bridges'), isFalse);
      expect(t.pack.ui.isEmpty, isTrue);
      expect(t.pack.shell.toJson(), const ShellLayoutSpec().toJson());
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
      const inkLight = Color(0xFF0B0B12);
      const inkDark = Color(0xFFF2F2F7);
      final l = t.pack.tokens.light;
      final d = t.pack.tokens.dark;
      for (final c in [l.scaffold!, l.surface!, l.surfaceHigh!, l.inputFill!]) {
        expect(AppTheme.contrastRatio(c, inkLight), greaterThanOrEqualTo(7));
      }
      for (final c in [d.scaffold!, d.surface!, d.surfaceHigh!, d.inputFill!]) {
        expect(AppTheme.contrastRatio(c, inkDark), greaterThanOrEqualTo(7));
      }
      expect(AppTheme.contrastRatio(l.accent!, l.surface!),
          greaterThanOrEqualTo(3));
      expect(AppTheme.contrastRatio(d.accent!, d.surface!),
          greaterThanOrEqualTo(3));
    });

    test('translucent colours are made opaque', () {
      final t = AssistantTheme.fromBrief({
        'name': 'Glass',
        'accent': '#336699',
        'light': {'background': '#00FFFFFF'},
      });
      expect(t.pack.tokens.light.scaffold!.a, 1);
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
      final (packs, _) = await pump(tester, {'theme': DefaultThemePacks.skyId});
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(packs.pack.id, DefaultThemePacks.skyId);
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
