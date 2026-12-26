import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/tokens/app_surfaces.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/tokens/buddy_tokens.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/theme/liquid_glass_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../glass_pack.dart';
import 'package:buddy/src/design/widgets/app_fab.dart';
import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/theme/shapes.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return ((la > lb ? la : lb) + .05) / ((la > lb ? lb : la) + .05);
}

void main() {
  test('non-glass packs keep the solid M3 button roles', () {
    for (final b in Brightness.values) {
      final theme = AppTheme.fromPack(DefaultThemePacks.paper, b);
      final scheme = theme.colorScheme;
      expect(
        theme.elevatedButtonTheme.style?.backgroundColor?.resolve({}),
        scheme.surfaceContainerLow,
      );
      expect(
        theme.elevatedButtonTheme.style?.foregroundColor?.resolve({}),
        scheme.primary,
      );
    }
  });

  for (final (name, theme) in [
    ('dark', AppTheme.fromPack(glassPack, Brightness.dark, accent: Colors.teal)),
    ('light', AppTheme.fromPack(glassPack, Brightness.light, accent: Colors.teal)),
  ]) {
    test('$name theme gives every modal surface the same colour and scrim', () {
      // The pack's tokens set the overlay opacity (Sky: its own per mode).
      final tokens = theme.extension<BuddyTokens>();
      // A glass pack: every raw Material modal (dialog, menus) shares
      // the thick-glass body colour GlassSurface paints.
      final overlay = LiquidGlassStyle.resolve(
        theme.colorScheme,
        tokens,
        thick: true,
      ).mid;
      expect(theme.dialogTheme.backgroundColor, overlay);
      // Sheets / drawers paint [GlassSurface] themselves; chrome stays clear.
      expect(theme.bottomSheetTheme.backgroundColor, Colors.transparent);
      expect(theme.bottomSheetTheme.modalBackgroundColor, Colors.transparent);
      expect(theme.drawerTheme.backgroundColor, Colors.transparent);
      expect(theme.drawerTheme.scrimColor, tokens!.barrier);
      expect(theme.popupMenuTheme.color, overlay);
      expect(theme.menuTheme.style?.backgroundColor?.resolve({}), overlay);
      expect(
        theme.dropdownMenuTheme.menuStyle?.backgroundColor?.resolve({}),
        overlay,
      );
      expect(theme.dialogTheme.barrierColor, tokens!.barrier);
      expect(theme.bottomSheetTheme.modalBarrierColor, tokens!.barrier);
      expect(theme.dialogTheme.shape, AppSurfaces.overlayShape);
      expect(theme.bottomSheetTheme.shape, AppSurfaces.sheetShape);
      // In-page cards are the thin-glass body, without an outline.
      expect(
        theme.cardTheme.color,
        LiquidGlassStyle.resolve(theme.colorScheme, tokens).mid,
      );
    });

    test('$name FABs use M3 primary-container, not mist wash', () {
      final scheme = theme.colorScheme;
      final fab = theme.floatingActionButtonTheme;
      expect(fab.backgroundColor, scheme.primaryContainer);
      expect(fab.foregroundColor, scheme.onPrimaryContainer);
      expect(fab.backgroundColor, AppFab.containerOf(scheme));
      expect(fab.foregroundColor, AppFab.inkOf(scheme));
      expect(fab.shape, isA<RoundedRectangleBorder>());
      expect((fab.shape! as RoundedRectangleBorder).side, BorderSide.none);
      expect(fab.enableFeedback, isTrue);
      expect(fab.extendedIconLabelSpacing, 10);
    });

    test(
      '$name filled buttons stay primary; elevated / outlined follow M3',
      () {
        final scheme = theme.colorScheme;
        // Filled theme leaves colors to Material so FilledButton.tonal can use
        // secondary-container; elevated / outlined set explicit roles.
        // Its buttons are liquid glass: a translucent fill seeded from the
        // role colour, and an ink re-checked against it (see
        // liquid_glass_controls_test for the contrast sweep).
        final elevatedFill =
            theme.elevatedButtonTheme.style?.backgroundColor?.resolve({});
        expect(elevatedFill, isNotNull);
        expect(elevatedFill!.a, lessThan(1));
        final elevatedInk =
            theme.elevatedButtonTheme.style?.foregroundColor?.resolve({})!;
        expect(
          _contrast(
            elevatedInk!,
            Color.alphaBlend(elevatedFill, theme.scaffoldBackgroundColor),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          theme.outlinedButtonTheme.style?.foregroundColor?.resolve({}),
          scheme.onSurfaceVariant,
        );
        expect(
          theme.outlinedButtonTheme.style?.backgroundColor?.resolve({}),
          Colors.transparent,
        );
        expect(
          theme.textButtonTheme.style?.foregroundColor?.resolve({}),
          AppTheme.readableOn(scheme.surface, scheme.primary, 4.5),
        );
      },
    );
  }

  test('AppFab shapes match Material 3 Expressive FAB radii', () {
    expect(AppFab.shape, isA<RoundedRectangleBorder>());
    expect(
      (AppFab.shape as RoundedRectangleBorder).borderRadius,
      const BorderRadius.all(Radius.circular(16)),
    );
    expect(
      (AppFab.smallShape as RoundedRectangleBorder).borderRadius,
      const BorderRadius.all(Radius.circular(12)),
    );
    expect(
      (AppFab.largeShape as RoundedRectangleBorder).borderRadius,
      const BorderRadius.all(Radius.circular(28)),
    );
  });

  testWidgets('AppFab reads primary-container floatingActionButtonTheme', (
    tester,
  ) async {
    late Color bg;
    late Color fg;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light, accent: Colors.teal),
        home: Builder(
          builder: (context) {
            bg = AppFab.backgroundOf(context);
            fg = AppFab.foregroundOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final scheme = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light, accent: Colors.teal).colorScheme;
    expect(bg, scheme.primaryContainer);
    expect(fg, scheme.onPrimaryContainer);
  });

  testWidgets('FloatingActionButton inherits primary-container fill', (
    tester,
  ) async {
    final theme = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light, accent: Colors.teal);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: null,
            child: Icon(Icons.add),
          ),
        ),
      ),
    );
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(FloatingActionButton),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.shape, isA<RoundedRectangleBorder>());
    expect(
      (material.shape! as RoundedRectangleBorder).borderRadius,
      const BorderRadius.all(Radius.circular(16)),
    );
    expect(material.color, theme.colorScheme.primaryContainer);
  });

  testWidgets('SkyFab paints primary-container capsule with label', (
    tester,
  ) async {
    final theme = AppTheme.fromPack(DefaultThemePacks.paper, Brightness.light, accent: Colors.teal);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          floatingActionButton: SkyFab(
            onPressed: () {},
            icon: AppIcons.pencil,
            label: 'Post',
          ),
        ),
      ),
    );
    expect(find.text('Post'), findsOneWidget);
    expect(find.byIcon(AppIcons.pencil), findsOneWidget);
    final material = tester.widget<Material>(
      find
          .descendant(of: find.byType(SkyFab), matching: find.byType(Material))
          .first,
    );
    expect(material.color, theme.colorScheme.primaryContainer);
  });

  test('glass panels read apart from the page in both themes', () {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      final page = theme.scaffoldBackgroundColor;
      final panel = Color.alphaBlend(AppSurfaces.card(theme.colorScheme), page);
      final gap = [
        (panel.r - page.r).abs(),
        (panel.g - page.g).abs(),
        (panel.b - page.b).abs(),
      ].reduce((a, b) => a > b ? a : b);
      expect(
        gap,
        greaterThan(0.02),
        reason: '${theme.brightness.name} $panel vs $page',
      );
    }
  });

  test('light glass stays translucent', () {
    final theme = AppTheme.fromPack(DefaultThemePacks.sky, Brightness.light);
    final tokens = theme.extension<BuddyTokens>()!;
    final scheme = theme.colorScheme;
    // The opacities are the pack's (Sky light: cards .96, modal chrome .88).
    expect(AppSurfaces.card(scheme, tokens: tokens).a, tokens.cardAlpha);
    expect(AppSurfaces.overlay(scheme, tokens: tokens).a, tokens.overlayAlpha);
    expect(tokens.cardAlpha, lessThan(1));
    // Modal chrome is more see-through than a card.
    expect(tokens.overlayAlpha, lessThan(tokens.cardAlpha));
  });

  test('Kashi action buttons are solid ink, flat', () {
    for (final b in Brightness.values) {
      final theme = AppTheme.fromPack(DefaultThemePacks.kashi, b);
      final fab = theme.floatingActionButtonTheme;
      expect(fab.backgroundColor, theme.colorScheme.onSurface);
      expect(fab.foregroundColor, theme.colorScheme.surface);
      expect(fab.elevation, 0);
    }
  });
}
