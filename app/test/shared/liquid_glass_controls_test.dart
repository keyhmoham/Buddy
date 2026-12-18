import 'package:buddy/src/core/theme/app_theme.dart';
import 'package:buddy/src/core/theme/default_theme_packs.dart';
import 'package:buddy/src/core/theme/liquid_glass_style.dart';
import 'package:buddy/src/core/theme/theme_chrome.dart';
import 'package:buddy/src/shared/widgets/liquid_glass.dart';
import 'package:buddy/src/shared/widgets/sky_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return ((la > lb ? la : lb) + .05) / ((la > lb ? lb : la) + .05);
}

Future<void> _pump(WidgetTester tester, ThemeData theme, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(theme: theme, home: Scaffold(body: Center(child: child))),
  );
  await tester.pumpAndSettle();
}

Color _materialColor(WidgetTester tester, Finder of) => tester
    .widget<Material>(
      find.descendant(of: of, matching: find.byType(Material)).first,
    )
    .color!;

void main() {
  test('accent glass is translucent and keeps its ink readable on the page '
      'in every Sky palette, light and dark', () {
    final sky = DefaultThemePacks.sky;
    for (final b in Brightness.values) {
      final theme = AppTheme.fromPack(sky, b);
      final page = theme.scaffoldBackgroundColor;
      for (final p in sky.palettes) {
        final glass = LiquidGlassStyle.accent(
          base: p.forBrightness(b).accent,
          ink: Colors.white,
          page: page,
          brightness: b,
        );
        expect(glass.top.a, lessThan(1), reason: '${p.id} $b see-through');
        expect(glass.bottom.a, lessThan(glass.top.a));
        final seen = Color.alphaBlend(glass.bottom, page);
        expect(
          _contrast(glass.ink, seen),
          greaterThanOrEqualTo(4.5),
          reason: '${p.id} $b ink on the thinnest part of the glass',
        );
      }
    }
  });

  testWidgets('Sky buttons are translucent glass; Paper buttons stay solid', (
    tester,
  ) async {
    const button = FilledButton(onPressed: _noop, child: Text('Top up'));
    final sky = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
    await _pump(tester, sky, button);
    expect(find.byType(LiquidGlass), findsOneWidget);
    expect(_materialColor(tester, find.byType(FilledButton)).a, lessThan(1));

    final paper = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light);
    await _pump(tester, paper, button);
    expect(find.byType(LiquidGlass), findsNothing);
    expect(_materialColor(tester, find.byType(FilledButton)).a, 1);
  });

  testWidgets('a disabled Sky button is flat, not glass', (tester) async {
    final sky = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.dark);
    await _pump(
      tester,
      sky,
      const FilledButton(onPressed: null, child: Text('Top up')),
    );
    expect(find.byType(LiquidGlass), findsNothing);
  });

  testWidgets('Sky FAB is translucent glass', (tester) async {
    for (final b in Brightness.values) {
      final sky = AppTheme.fromPack(DefaultThemePacks.sky, b);
      await _pump(tester, sky, const SkyFab(onPressed: _noop, icon: Icons.add));
      expect(find.byType(LiquidGlass), findsOneWidget, reason: '$b');
      expect(_materialColor(tester, find.byType(SkyFab)).a, lessThan(1));
    }
    final paper = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light);
    await _pump(
      tester,
      paper,
      const SkyFab(onPressed: _noop, icon: Icons.add),
    );
    expect(find.byType(LiquidGlass), findsNothing);
  });

  testWidgets('the filled stage card (Wallet) is accent glass in Sky', (
    tester,
  ) async {
    const card = FeatureStageCard(
      title: 'Wallet',
      subtitle: 'Credits',
      icon: Icons.wallet,
      filled: true,
      onTap: _noop,
    );
    for (final b in Brightness.values) {
      final sky = AppTheme.fromPack(DefaultThemePacks.sky, b);
      await _pump(tester, sky, card);
      final glass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
      expect(glass.accent, isNotNull, reason: '$b');
      expect(glass.fill, isFalse, reason: 'the Material paints the fill');
      expect(_materialColor(tester, find.byType(FeatureStageCard)).a,
          lessThan(1));
    }
  });

  testWidgets('glassFill only touches liquid-glass packs', (tester) async {
    late Color sky, paper;
    const red = Color(0xFFD32F2F);
    await _pump(
      tester,
      AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light),
      Builder(builder: (c) {
        sky = ThemeChrome.glassFill(c, red);
        return const SizedBox();
      }),
    );
    await _pump(
      tester,
      AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light),
      Builder(builder: (c) {
        paper = ThemeChrome.glassFill(c, red);
        return const SizedBox();
      }),
    );
    expect(sky.a, lessThan(1));
    expect(paper, red);
  });
}

void _noop() {}
