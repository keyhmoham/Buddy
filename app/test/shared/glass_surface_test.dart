import 'package:buddy/src/core/theme/app_surfaces.dart';
import 'package:buddy/src/core/theme/app_theme.dart';
import 'package:buddy/src/core/theme/buddy_tokens.dart';
import 'package:buddy/src/core/theme/default_theme_packs.dart';
import 'package:buddy/src/core/theme/liquid_glass_style.dart';
import 'package:buddy/src/shared/widgets/glass_surface.dart';
import 'package:buddy/src/shared/widgets/liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Color _fill(WidgetTester tester) => tester
    .widget<Material>(
      find.descendant(
        of: find.byType(GlassSurface),
        matching: find.byType(Material),
      ),
    )
    .color!;

void main() {
  testWidgets('an in-page card follows the pack card recipe: Paper stays '
      'quiet and opaque, Sky is liquid glass', (tester) async {
    final paper = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: paper,
        home: const GlassSurface(
          border: false,
          borderRadius: BorderRadius.zero,
          child: SizedBox(width: 120, height: 80),
        ),
      ),
    );
    expect(_fill(tester).a, 1);
    expect(find.byType(LiquidGlass), findsNothing);

    final sky = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: sky,
        home: const GlassSurface(
          border: false,
          borderRadius: BorderRadius.zero,
          child: SizedBox(width: 120, height: 80),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlass), findsOneWidget);
    // The fill is painted by the glass; the Material on top is clear.
    expect(_fill(tester), Colors.transparent);
  });

  testWidgets('liquid glass blurs only what floats: a card in a scroll view '
      'is tinted, a fixed surface is frosted', (tester) async {
    final sky = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.dark);
    const card = GlassSurface(child: SizedBox(width: 120, height: 80));
    await tester.pumpWidget(
      MaterialApp(theme: sky, home: const Scaffold(body: card)),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        theme: sky,
        home: Scaffold(body: ListView(children: const [card])),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlass), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('high contrast turns the glass off', (tester) async {
    final sky = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(highContrast: true),
        child: MaterialApp(
          theme: sky,
          home: const GlassSurface(child: SizedBox(width: 120, height: 80)),
        ),
      ),
    );
    expect(find.byType(LiquidGlass), findsNothing);
  });

  Future<BorderSide> cardSide(
    WidgetTester tester,
    ThemeData theme, {
    double? alpha,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: GlassSurface(
          alpha: alpha,
          child: const SizedBox(width: 120, height: 80),
        ),
      ),
    );
    // MaterialApp animates between themes; read the settled one.
    await tester.pumpAndSettle();
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(GlassSurface),
        matching: find.byType(Material),
      ),
    );
    return (material.shape! as OutlinedBorder).side;
  }

  testWidgets('Sky cards carry no outline in light or dark; its modal glass '
      'and other packs keep theirs', (tester) async {
    for (final b in Brightness.values) {
      final sky = AppTheme.fromPack(DefaultThemePacks.sky, b);
      expect(await cardSide(tester, sky), BorderSide.none, reason: '$b');
      final overlay = sky.extension<BuddyTokens>()!.overlayAlpha;
      expect(
        (await cardSide(tester, sky, alpha: overlay)).style,
        BorderStyle.solid,
        reason: 'modal chrome keeps its hairline ($b)',
      );
      final paper = AppTheme.fromPack(DefaultThemePacks.paper, b);
      expect(
        (await cardSide(tester, paper)).style,
        BorderStyle.solid,
        reason: 'paper cards keep theirs ($b)',
      );
    }
  });

  testWidgets('light modal glass stays translucent', (tester) async {
    final theme = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
    final tokens = theme.extension<BuddyTokens>()!;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const GlassSurface(
          alpha: AppSurfaces.overlayAlpha,
          border: false,
          child: SizedBox(width: 120, height: 80),
        ),
      ),
    );
    // Modal chrome is the denser glass, at the pack's overlay opacity, and
    // still translucent.
    final style = LiquidGlassStyle.of(
      tester.element(find.byType(GlassSurface)),
      thick: true,
    );
    expect(style.top.a, closeTo(tokens.overlayAlpha, 0.01));
    expect(style.top.a, lessThan(1));
    expect(style.bottom.a, lessThan(style.top.a));
    expect(tester.widget<LiquidGlass>(find.byType(LiquidGlass)).thick, isTrue);
  });

  testWidgets('a zero radius stays square: full-bleed pages and docked '
      'sidebars do not take the pack card corners', (tester) async {
    final theme = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.dark);
    // The pack's card recipe is rounded, so a plain card would be too.
    expect(
      theme.extension<BuddyTokens>()!.control('card').radius,
      greaterThan(0),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const GlassSurface(
          border: false,
          borderRadius: BorderRadius.zero,
          child: SizedBox(width: 120, height: 80),
        ),
      ),
    );
    final shape = tester
        .widget<Material>(
          find.descendant(
            of: find.byType(GlassSurface),
            matching: find.byType(Material),
          ),
        )
        .shape;
    expect(shape, isA<RoundedRectangleBorder>());
    expect((shape! as RoundedRectangleBorder).borderRadius, BorderRadius.zero);
  });
}
