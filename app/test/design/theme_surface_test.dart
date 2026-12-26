import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/theme/liquid_glass_style.dart';
import 'package:buddy/src/design/theme/theme_chrome.dart';
import 'package:buddy/src/design/tokens/theme_roles.dart';
import 'package:buddy/src/design/tokens/theme_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<T> _read<T>(
  WidgetTester tester,
  ThemeData theme,
  T Function(BuildContext) read, {
  bool highContrast = false,
}) async {
  late T out;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(highContrast: highContrast),
      child: MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            out = read(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return out;
}

void main() {
  final sky = DefaultThemePacks.sky;
  final paper = DefaultThemePacks.paper;
  final kashi = DefaultThemePacks.kashi;

  for (final b in Brightness.values) {
    testWidgets('page role is the scaffold colour in every pack ($b)', (
      tester,
    ) async {
      for (final pack in [sky, paper, kashi]) {
        final theme = AppTheme.fromPack(pack, b);
        final page = await _read(
          tester,
          theme,
          (c) => c.surfaceColor(SurfaceRole.page),
        );
        expect(page, theme.scaffoldBackgroundColor, reason: pack.id);
      }
    });

    testWidgets('Sky: cards and overlays are glass, insets a see-through '
        'wash ($b)', (tester) async {
      final theme = AppTheme.fromPack(sky, b);
      final glass = LiquidGlassStyle.resolve(
        theme.colorScheme,
        theme.extension(),
      );
      final thick = LiquidGlassStyle.resolve(
        theme.colorScheme,
        theme.extension(),
        thick: true,
      );
      final card = await _read(
        tester,
        theme,
        (c) => c.surfaceColor(SurfaceRole.card),
      );
      final overlay = await _read(
        tester,
        theme,
        (c) => c.surfaceColor(SurfaceRole.overlay),
      );
      final inset = await _read(
        tester,
        theme,
        (c) => c.surfaceColor(SurfaceRole.inset),
      );
      final soft = await _read(
        tester,
        theme,
        (c) => c.surfaceColor(SurfaceRole.insetSoft),
      );
      expect(card, glass.mid);
      expect(overlay, thick.mid);
      expect(inset.a, inInclusiveRange(.01, .2));
      expect(soft.a, lessThan(inset.a));
    });

    testWidgets('Paper and Kashi keep solid tones for every role ($b)', (
      tester,
    ) async {
      for (final pack in [paper, kashi]) {
        final theme = AppTheme.fromPack(pack, b);
        for (final role in SurfaceRole.values) {
          final c = await _read(tester, theme, (ctx) => ctx.surfaceColor(role));
          expect(c.a, 1, reason: '${pack.id} $role');
        }
      }
    });
  }

  testWidgets('docked panes are the page under glass (cards stay raised on '
      'them) and a flat tone elsewhere', (tester) async {
    for (final b in Brightness.values) {
      final skyTheme = AppTheme.fromPack(sky, b);
      final pane = await _read(
        tester,
        skyTheme,
        (c) => c.surfaceColor(SurfaceRole.pane),
      );
      final card = await _read(
        tester,
        skyTheme,
        (c) => c.surfaceColor(SurfaceRole.card),
      );
      expect(pane, skyTheme.scaffoldBackgroundColor);
      expect(pane, isNot(card));
      final paperTheme = AppTheme.fromPack(paper, b);
      final paperPane = await _read(
        tester,
        paperTheme,
        (c) => c.surfaceColor(SurfaceRole.pane),
      );
      expect(paperPane, paperTheme.colorScheme.surfaceContainerLow);
    }
    final edge = await _read(
      tester,
      AppTheme.fromPack(sky, Brightness.light),
      (c) => c.surfaceEdge(SurfaceRole.pane),
    );
    expect(edge.style, BorderStyle.solid);
  });

  testWidgets('raised: accent tint without outline under glass, surface on '
      'a hairline in flat packs', (tester) async {
    final skyTheme = AppTheme.fromPack(sky, Brightness.light);
    final fill = await _read(
      tester,
      skyTheme,
      (c) => c.surfaceColor(SurfaceRole.raised),
    );
    final edge = await _read(
      tester,
      skyTheme,
      (c) => c.surfaceEdge(SurfaceRole.raised),
    );
    expect(fill.a, lessThan(.5));
    expect(edge, BorderSide.none);
    final kashiTheme = AppTheme.fromPack(kashi, Brightness.light);
    final flat = await _read(
      tester,
      kashiTheme,
      (c) => c.surfaceColor(SurfaceRole.raised),
    );
    final flatEdge = await _read(
      tester,
      kashiTheme,
      (c) => c.surfaceEdge(SurfaceRole.raised),
    );
    expect(flat, kashiTheme.colorScheme.surface);
    expect(flatEdge.style, BorderStyle.solid);
  });

  testWidgets('search field is framed by glass in Sky, outlined elsewhere', (
    tester,
  ) async {
    final sky = DefaultThemePacks.sky;
    final skyDeco = await _read(
      tester,
      AppTheme.fromPack(sky, Brightness.dark),
      (c) => ThemeChrome.searchDecoration(c),
    );
    expect(skyDeco.filled, isFalse);
    expect(
      (skyDeco.enabledBorder! as OutlineInputBorder).borderSide,
      BorderSide.none,
    );
    final paperDeco = await _read(
      tester,
      AppTheme.fromPack(DefaultThemePacks.paper, Brightness.dark),
      (c) => ThemeChrome.searchDecoration(c),
    );
    expect(paperDeco.filled, isTrue);
  });

  testWidgets('high contrast turns glass roles solid again', (tester) async {
    final theme = AppTheme.fromPack(sky, Brightness.light);
    final card = await _read(
      tester,
      theme,
      (c) => c.surfaceColor(SurfaceRole.card),
      highContrast: true,
    );
    expect(card.a, 1);
  });

  testWidgets('edges: Sky cards have none, overlays keep a glass line; '
      'Paper cards keep the hairline', (tester) async {
    final skyTheme = AppTheme.fromPack(sky, Brightness.dark);
    final cardEdge = await _read(
      tester,
      skyTheme,
      (c) => c.surfaceEdge(SurfaceRole.card),
    );
    final overlayEdge = await _read(
      tester,
      skyTheme,
      (c) => c.surfaceEdge(SurfaceRole.overlay),
    );
    final insetEdge = await _read(
      tester,
      skyTheme,
      (c) => c.surfaceEdge(SurfaceRole.inset),
    );
    expect(cardEdge, BorderSide.none);
    expect(overlayEdge.style, BorderStyle.solid);
    expect(
      overlayEdge.color,
      LiquidGlassStyle.resolve(
        skyTheme.colorScheme,
        skyTheme.extension(),
        thick: true,
      ).line,
    );
    expect(insetEdge, BorderSide.none);

    final paperEdge = await _read(
      tester,
      AppTheme.fromPack(paper, Brightness.light),
      (c) => c.surfaceEdge(SurfaceRole.card),
    );
    expect(paperEdge.style, BorderStyle.solid);
  });

  testWidgets('decorations: glass gradient in Sky, flat fill in Paper, '
      'one implementation behind ThemeChrome', (tester) async {
    final skyDeco = await _read(
      tester,
      AppTheme.fromPack(sky, Brightness.light),
      (c) => c.surfaceDecoration(SurfaceRole.card),
    );
    expect(skyDeco.gradient, isNotNull);
    expect(skyDeco.color, isNull);
    final paperDeco = await _read(
      tester,
      AppTheme.fromPack(paper, Brightness.light),
      (c) => c.surfaceDecoration(SurfaceRole.card),
    );
    expect(paperDeco.gradient, isNull);
    expect(paperDeco.color!.a, 1);
    final viaChrome = await _read(
      tester,
      AppTheme.fromPack(paper, Brightness.light),
      (c) => ThemeChrome.cardDecoration(c),
    );
    expect(viaChrome.color, paperDeco.color);
    final inset = await _read(
      tester,
      AppTheme.fromPack(sky, Brightness.light),
      (c) => c.surfaceDecoration(SurfaceRole.inset),
    );
    expect(inset.gradient, isNull);
    expect(inset.border, isNull);
  });

  testWidgets('legacy ThemeRoles.wellFill is the inset role', (tester) async {
    for (final pack in [sky, paper]) {
      final theme = AppTheme.fromPack(pack, Brightness.light);
      final well = await _read(tester, theme, ThemeRoles.wellFill);
      final inset = await _read(
        tester,
        theme,
        (c) => c.surfaceColor(SurfaceRole.inset),
      );
      expect(well, inset, reason: pack.id);
    }
  });
}
