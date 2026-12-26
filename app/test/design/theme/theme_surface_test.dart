import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/theme/theme_chrome.dart';
import 'package:buddy/src/design/tokens/theme_roles.dart';
import 'package:buddy/src/design/tokens/theme_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../glass_pack.dart';

Future<T> _read<T>(
  WidgetTester tester,
  ThemePack pack,
  Brightness b,
  T Function(BuildContext) read,
) async {
  late T out;
  await tester.pumpWidget(
    Theme(
      data: AppTheme.fromPack(pack, b),
      child: Builder(
        builder: (context) {
          out = read(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return out;
}

void main() {
  for (final b in Brightness.values) {
    testWidgets('a page and a pane are the ground of the theme ($b)', (
      tester,
    ) async {
      for (final pack in DefaultThemePacks.all) {
        final (page, pane, ground) = await _read(
          tester,
          pack,
          b,
          (c) => (
            c.surfaceColor(SurfaceRole.page),
            c.surfaceColor(SurfaceRole.pane),
            Theme.of(c).scaffoldBackgroundColor,
          ),
        );
        expect((page, pane), (ground, ground), reason: pack.id);
      }
    });

    testWidgets('cards and overlays are solid, or as thin as the theme says '
        '($b)', (tester) async {
      Future<(double, double)> solid(ThemePack pack) => _read(
        tester,
        pack,
        b,
        (c) => (
          c.surfaceColor(SurfaceRole.card).a,
          c.surfaceColor(SurfaceRole.overlay).a,
        ),
      );
      expect(await solid(DefaultThemePacks.sky), (1.0, 1.0));
      final (card, overlay) = await solid(glassPack);
      expect(card, closeTo(.7, .01));
      expect(overlay, closeTo(.8, .01));
    });

    testWidgets('a well is a thin wash, quieter still where it is soft ($b)', (
      tester,
    ) async {
      final (inset, soft, well) = await _read(
        tester,
        DefaultThemePacks.sky,
        b,
        (c) => (
          c.surfaceColor(SurfaceRole.inset),
          c.surfaceColor(SurfaceRole.insetSoft),
          ThemeRoles.wellFill(c),
        ),
      );
      expect(inset.a, inInclusiveRange(.01, .2));
      expect(soft.a, lessThan(inset.a));
      expect(well, inset);
    });
  }

  testWidgets('a card has an edge and a shadow only where the theme draws '
      'them', (tester) async {
    Future<ShapeDecoration> card(ThemePack pack) => _read(
      tester,
      pack,
      Brightness.light,
      (c) => c.surfaceDecoration(SurfaceRole.card),
    );
    final sky = await card(DefaultThemePacks.sky);
    OutlinedBorder shape(ShapeDecoration box) => box.shape as OutlinedBorder;
    expect(sky.shape, RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)));
    expect(shape(await card(DefaultThemePacks.paper)).side.width, 1);
    final brutal = await card(DefaultThemePacks.neoBrutal);
    expect(shape(brutal).side.width, 2);
    expect((brutal.shape as RoundedRectangleBorder).borderRadius, BorderRadius.zero);
    expect(brutal.shadows!.single.blurRadius, 0);
    expect(brutal.shadows!.single.offset, const Offset(4, 4));
  });

  testWidgets('numbers of the design follow the theme', (tester) async {
    final pack = ThemePack(
      meta: const ThemePackMeta(id: 'test.half', name: 'Half'),
      changes: ThemeChanges.of([
        SpaceProps.scale.to(.8),
        SizeProps.icons.to(1.25),
        MotionProps.scale.to(.5),
        ShapeProps.card.to(14),
        ShapeProps.inner.to(10),
        ShapeProps.control.to(8),
        ShapeProps.small.to(6),
        TextProps.titleWeight.to(600),
      ]),
    );
    await _read(tester, pack, Brightness.light, (c) {
      expect(c.space(10), 8);
      expect(c.insets(const EdgeInsets.all(10)), const EdgeInsets.all(8));
      expect(c.iconSize(20), 25);
      expect(c.motion(200), const Duration(milliseconds: 100));
      expect([for (final r in [0.0, 6.0, 12.0, 16.0, 20.0, 28.0]) c.corner(r)], [
        0, 3, 6, 8, 10, 14, //
      ]);
      expect(c.weight(700), FontWeight.w600);
      expect(c.weight(400), FontWeight.w400);
      return null;
    });
    // The design itself gives back what it is given.
    await _read(tester, DefaultThemePacks.sky, Brightness.light, (c) {
      for (final n in [2.0, 7.0, 12.0, 18.0, 24.0, 28.0, 40.0]) {
        expect((c.space(n), c.iconSize(n), c.corner(n)), (n, n, n));
      }
      expect(c.motion(220), const Duration(milliseconds: 220));
      return null;
    });
  });

  testWidgets('a person who wants less movement waits for none', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (c) {
            expect(c.motion(300), const Duration(microseconds: 1));
            return const SizedBox();
          },
        ),
      ),
    );
  });

  testWidgets('portraits keep the share of their size that the theme cuts', (
    tester,
  ) async {
    Future<double> corner(ThemePack p, double size) => _read(
      tester,
      p,
      Brightness.light,
      (c) => c.avatarBorderRadius(size).topLeft.x,
    );
    expect(await corner(DefaultThemePacks.sky, 50), 16);
    expect(await corner(DefaultThemePacks.sky, 100), 32);
    expect(await corner(DefaultThemePacks.cupertino, 50), 25);
    expect(await corner(DefaultThemePacks.neoBrutal, 50), 0);
  });

  testWidgets('states have their colours in every theme', (tester) async {
    for (final pack in DefaultThemePacks.all) {
      await _read(tester, pack, Brightness.light, (c) {
        final p = c.style.palette;
        expect(ThemeRoles.status(c, 'failed'), p.danger);
        expect(ThemeRoles.status(c, 'online'), isNot(p.danger));
        expect(ThemeRoles.selectedFill(c), p.soft);
        expect(ThemeRoles.identity(c, 'one'), ThemeRoles.identity(c, 'two'));
        return null;
      });
    }
  });
}
