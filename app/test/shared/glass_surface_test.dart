import 'package:buddy/src/core/theme/app_surfaces.dart';
import 'package:buddy/src/core/theme/app_theme.dart';
import 'package:buddy/src/core/theme/buddy_tokens.dart';
import 'package:buddy/src/core/theme/default_theme_packs.dart';
import 'package:buddy/src/shared/widgets/glass_surface.dart';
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
  testWidgets('an in-page card follows the pack card recipe: Sky keeps it '
      'quiet and opaque', (tester) async {
    final theme = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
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
    expect(_fill(tester), theme.colorScheme.surface);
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
    // Modal chrome follows the sheet recipe (glass) at the pack's opacity.
    expect(_fill(tester).a, tokens.overlayAlpha);
    expect(_fill(tester).a, lessThan(1));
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
