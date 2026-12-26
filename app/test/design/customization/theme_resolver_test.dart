import 'dart:math';

import 'package:buddy/src/design/customization/app_style.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/customization/theme_resolver.dart';
import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemePack _pack(List<Change> changes) => ThemePack(
  meta: const ThemePackMeta(id: 'test.mine', name: 'Mine'),
  changes: ThemeChanges.of(changes),
);

void main() {
  test('whatever a theme asks for, the app stays readable and in its ranges', () {
    // Themes nobody would design: every value drawn at random, far outside
    // its range too.
    final random = Random(7);
    Color colour() => Color(0xFF000000 | random.nextInt(0x1000000));
    for (var n = 0; n < 250; n++) {
      final changes = <String, Object?>{
        for (final p in Props.all)
          if (random.nextInt(3) == 0)
            p.path: switch (p) {
              NumberProp() => random.nextDouble() * 200 - 50,
              FlagProp() => random.nextBool(),
              ColorProp() => colorToHex(colour()),
              ChoiceProp() => p.values[random.nextInt(p.values.length)].name,
              OrderProp() => [...p.order.known]..shuffle(random),
            },
      };
      final pack = ThemePack(
        meta: ThemePackMeta(id: 'test.$n', name: '$n'),
        changes: ThemeChanges(all: changes),
      );
      for (final b in Brightness.values) {
        final style = ThemeResolver.resolve(pack, b), p = style.palette;
        final why = 'theme $n $b';
        for (final prop in Props.all.whereType<NumberProp>()) {
          final v = style(prop), r = prop.range;
          expect(
            r.also.contains(v) || (v >= r.min - .001 && v <= r.max + .001),
            isTrue,
            reason: '${prop.path} is $v, $why',
          );
        }
        for (final (name, ink, ground) in [
          ('ink on page', p.ink, p.page),
          ('ink on card', p.ink, p.card),
          ('second line on page', p.secondary, p.page),
          ('second line on card', p.secondary, p.card),
          ('note', p.muted, p.card),
          ('accent as text', p.accentText, p.page),
          ('chosen', p.onSoft, p.soft),
          ('ask', p.onSoft, p.ask),
          ('badge', p.onUnread, p.unread),
          ('avatar', p.onAvatar, p.avatar),
          ('message', p.onBubbleIn, p.bubbleIn),
          ('own message', p.onBubbleOut, p.bubbleOut),
        ]) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(style(ColorProps.textContrast) - .02),
            reason: '$name, $why',
          );
        }
        expect(
          contrastRatio(p.accent, p.card),
          greaterThanOrEqualTo(style(ColorProps.shapeContrast) - .02),
          reason: why,
        );
      }
    }
  });

  test('says what it did not take over, and why', () {
    final style = ThemeResolver.resolve(
      _pack([TextProps.body.to(9), ColorProps.ink.to(const Color(0xFFEEEEEE))]),
      Brightness.light,
    );
    final body = style.findings.firstWhere((f) => f.name == 'text.body');
    expect((body.asked, body.used), (9, 14.0));
    expect(body.source.url, contains('apple.com'));
    expect(style.findings.map((f) => f.name), contains('color.ink'));
  });

  test('says nothing about colours the theme did not choose', () {
    // The accent makes every other colour; only itself was asked for.
    final style = ThemeResolver.resolve(
      _pack([ColorProps.accent.to(const Color(0xFFFFF200))]),
      Brightness.light,
    );
    expect(
      style.findings.map((f) => f.name),
      everyElement(ColorProps.accent.path),
    );
  });

  test('an accent of a person goes before the one of the theme', () {
    final pack = _pack([ColorProps.accent.to(const Color(0xFF884422))]);
    Color accent({ThemePaletteOption? o}) =>
        ThemeResolver.resolve(pack, Brightness.light, palette: o).palette.accent;
    expect(accent(), const Color(0xFF884422));
    expect(
      accent(
        o: const ThemePaletteOption(
          id: 'mine',
          label: '',
          accent: Color(0xFF224488),
        ),
      ),
      const Color(0xFF224488),
    );
  });

  test('a place takes its own colour, or the accent', () {
    const nav = Color(0xFF3F35C0);
    final style = ThemeResolver.resolve(
      _pack([ColorProps.navigation.to(nav)]),
      Brightness.light,
    );
    expect(style.accentOf(ColorProps.navigation), nav);
    expect(style.accentOf(ColorProps.feed), style.palette.accent);
  });

  test('who asks the device for more contrast gets it in every theme', () {
    for (final pack in DefaultThemePacks.all) {
      for (final b in Brightness.values) {
        final style = ThemeResolver.resolve(pack, b, highContrast: true);
        final p = style.palette;
        expect(contrastRatio(p.secondary, p.card), greaterThanOrEqualTo(6.99));
        expect(p.island.a, 1);
        expect(style(SurfaceProps.overlayOpacity), 1);
        expect(style(ShapeProps.cardLine), greaterThanOrEqualTo(1));
      }
    }
  });

  test('the theme of the app carries the style it was made from', () {
    final theme = AppTheme.fromPack(
      DefaultThemePacks.fluent,
      Brightness.dark,
      window: WindowKind.desktop,
    );
    final style = theme.extension<AppStyle>()!;
    expect(style.themeId, DefaultThemePacks.fluentId);
    expect(style.window, WindowKind.desktop);
    expect(theme.scaffoldBackgroundColor, style.palette.page);
  });
}
