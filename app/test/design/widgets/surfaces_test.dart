import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/widgets/app_fab.dart';
import 'package:buddy/src/design/widgets/chat_parts.dart';
import 'package:buddy/src/design/widgets/glass_surface.dart';
import 'package:buddy/src/design/widgets/halo_avatar.dart';
import 'package:buddy/src/design/widgets/sky_backdrop.dart';
import 'package:buddy/src/design/widgets/soft_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../glass_pack.dart';

Future<void> _show(
  WidgetTester tester,
  ThemePack pack,
  Widget child, {
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      // A theme of its own each time, not one that eases into the next.
      key: UniqueKey(),
      theme: AppTheme.fromPack(pack, brightness),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

Material _materialOf<T extends Widget>(WidgetTester tester) =>
    tester.widget<Material>(
      find.descendant(of: find.byType(T), matching: find.byType(Material)).first,
    );

ThemePack _with(List<Change> changes) => ThemePack(
  meta: const ThemePackMeta(id: 'test.mine', name: 'Mine'),
  changes: ThemeChanges.of(changes),
);

void main() {
  const box = SizedBox(width: 120, height: 80);

  testWidgets('a card is solid in the design and glass in a theme of glass', (
    tester,
  ) async {
    await _show(tester, DefaultThemePacks.sky, const GlassSurface(child: box));
    expect(_materialOf<GlassSurface>(tester).color!.a, 1);
    expect(find.byType(BackdropFilter), findsNothing);
    await _show(tester, glassPack, const GlassSurface(child: box));
    expect(_materialOf<GlassSurface>(tester).color!.a, lessThan(1));
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('a card in a list does not blur: nothing passes behind it', (
    tester,
  ) async {
    await _show(
      tester,
      glassPack,
      ListView(children: const [GlassSurface(child: box)]),
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('a surface from edge to edge has no corners in any theme', (
    tester,
  ) async {
    for (final pack in [...DefaultThemePacks.all, glassPack]) {
      await _show(
        tester,
        pack,
        const GlassSurface(borderRadius: BorderRadius.zero, child: box),
      );
      final shape = _materialOf<GlassSurface>(tester).shape;
      expect(
        (shape! as dynamic).borderRadius,
        BorderRadius.zero,
        reason: pack.id,
      );
    }
  });

  testWidgets('SoftCard, bars and floating buttons take their shape from the '
      'theme', (tester) async {
    final pack = _with([
      ShapeProps.card.to(4),
      ShapeProps.inner.to(4),
      ShapeProps.bar.to(6),
      ShapeProps.fab.to(8),
      ShapeProps.cardLine.to(2),
    ]);
    double corner<T extends Widget>() =>
        (_materialOf<T>(tester).shape! as RoundedRectangleBorder)
            .borderRadius
            .resolve(TextDirection.ltr)
            .topLeft
            .x;
    await _show(tester, pack, SoftCard(onTap: () {}, child: box));
    expect(corner<SoftCard>(), 4);
    expect(
      (_materialOf<SoftCard>(tester).shape! as OutlinedBorder).side.width,
      2,
    );
    await _show(tester, pack, const ChatIsland(child: box));
    expect(corner<ChatIsland>(), 6);
    await _show(tester, pack, SkyFab(onPressed: () {}, label: 'Post'));
    expect(corner<SkyFab>(), 8);
  });

  testWidgets('a card stays neutral when it is given an accent', (
    tester,
  ) async {
    await _show(
      tester,
      DefaultThemePacks.sky,
      SoftCard(accent: const Color(0xFFE11D48), child: box),
    );
    final fill = _materialOf<SoftCard>(tester).color!;
    expect((fill.r, fill.g), (fill.g, fill.b));
  });

  testWidgets('the ring of portraits and the glow of a page are for themes '
      'that ask for them', (tester) async {
    const page = SkyBackdrop(child: HaloRing(child: box));
    Finder painted<T extends Widget>(bool Function(CustomPaint) test) =>
        find.descendant(
          of: find.byType(T),
          matching: find.byWidgetPredicate((w) => w is CustomPaint && test(w)),
        );
    for (final (pack, there) in [
      (DefaultThemePacks.sky, false),
      (glassPack, true),
    ]) {
      await _show(tester, pack, page);
      final expected = there ? findsOneWidget : findsNothing;
      expect(painted<HaloRing>((_) => true), expected);
      expect(
        painted<SkyBackdrop>((p) => p.painter is SkyAtmospherePainter),
        expected,
      );
    }
  });
}
