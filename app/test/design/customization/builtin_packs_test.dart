import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/design_styles.dart';
import 'package:buddy/src/design/customization/feature_slots.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/src/design/customization/theme_pack_codec.dart';
import 'package:buddy/src/design/customization/app_style.dart';

void main() {
  test('the first theme is the design of the app: it changes nothing', () {
    expect(DefaultThemePacks.all.first.id, DefaultThemePacks.defaultPackId);
    expect(DefaultThemePacks.sky.changes.isEmpty, isTrue);
    expect(DefaultThemePacks.byId('missing').id, DefaultThemePacks.skyId);
    for (final b in Brightness.values) {
      final sky = ThemeResolver.resolve(DefaultThemePacks.sky, b);
      final standard = ThemeResolver.standard(b);
      for (final p in Props.all) {
        expect(sky(p), standard(p), reason: '${p.path} $b');
      }
    }
  });

  for (final pack in DefaultThemePacks.all) {
    group(pack.id, () {
      test('is a valid package and survives a file', () {
        expect(pack.validate(), isNull);
        final again = ThemePackCodec.decode(pack.encode());
        expect(again.id, pack.id);
        expect(again.accent, pack.accent);
        expect(again.changes.toJson(), pack.changes.toJson());
        expect(
          [for (final p in again.palettes) p.toJson()],
          [for (final p in pack.palettes) p.toJson()],
        );
      });

      test('keeps the standards by itself, in every accent', () {
        for (final b in Brightness.values) {
          for (final w in WindowKind.values) {
            expect(
              ThemeResolver.resolve(pack, b, window: w).findings,
              isEmpty,
              reason: '$b $w',
            );
          }
          for (final o in pack.selectablePalettes) {
            final style = ThemeResolver.resolve(pack, b, palette: o);
            expect(style.findings, isEmpty, reason: '${o.id} $b');
          }
        }
      });

      test('its text reads in every accent, light and dark', () {
        final aaa = pack.id == DefaultThemePacks.contrastId;
        final text = aaa ? 6.99 : 4.49, shape = aaa ? 4.49 : 2.99;
        for (final b in Brightness.values) {
          for (final o in pack.selectablePalettes) {
            final s = AppTheme.fromPack(pack, b, paletteId: o.id).colorScheme;
            for (final (name, ink, ground, least) in [
              ('text', s.onSurface, s.surface, text),
              ('second line', s.onSurfaceVariant, s.surface, text),
              ('accent text', s.onPrimaryContainer, s.primaryContainer, text),
              ('chosen', s.onSecondaryContainer, s.secondaryContainer, text),
              ('button', s.onPrimary, s.primary, 4.49),
              ('error', s.onError, s.error, 4.49),
              ('accent', s.primary, s.surface, shape),
              ('error on page', s.error, s.surface, shape),
            ]) {
              expect(
                contrastRatio(ink, ground),
                greaterThanOrEqualTo(least),
                reason: '$name, ${o.id} $b',
              );
            }
          }
        }
      });

      test('offers the shared accents, and starts with one of them', () {
        expect(pack.palettes, isEmpty);
        expect(
          [for (final o in pack.selectablePalettes) o.id],
          [for (final o in Accents.all) o.id],
        );
        expect(Accents.byId(pack.accent), isNotNull);
        expect(pack.defaultPalette.id, pack.accent);
      });
    });
  }

  test('Kashi is limestone by day and night blue by night', () {
    final light = AppTheme.fromPack(DefaultThemePacks.kashi, Brightness.light);
    final dark = AppTheme.fromPack(DefaultThemePacks.kashi, Brightness.dark);
    expect(DefaultThemePacks.kashi.defaultPalette.id, 'indigo');
    expect(light.scaffoldBackgroundColor, const Color(0xFFF4F1EA));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF0A1020));
  });

  test('Paper stays a warm grey', () {
    expect(DefaultThemePacks.paper.defaultPalette.muted, isTrue);
    for (final b in Brightness.values) {
      final scheme = AppTheme.fromPack(DefaultThemePacks.paper, b).colorScheme;
      expect(HSLColor.fromColor(scheme.primary).saturation, lessThan(.25));
      expect(scheme.primary.r, greaterThan(scheme.primary.b));
    }
  });

  test('there are at most thirty accents, told apart by id, name and colour', () {
    final all = Accents.all;
    expect(all.length, lessThanOrEqualTo(30));
    for (final of in <Object Function(ThemePaletteOption)>[
      (o) => o.id,
      (o) => o.label,
      (o) => o.accent,
      (o) => o.forBrightness(Brightness.dark).accent,
    ]) {
      expect({for (final o in all) of(o)}, hasLength(all.length));
    }
  });

  test('an accent that is no longer offered goes to the closest one', () {
    for (final (old, now) in const [
      (Color(0xFF23409A), 'indigo'),
      (Color(0xFFE11D48), 'pink'),
      (Color(0xFF111827), 'ink'),
      (Color(0xFF7E5000), 'brown'),
      (Color(0xFF0D47A1), 'indigo'),
    ]) {
      expect(Accents.nearest(old).id, now);
    }
  });

  test('a theme with accents of its own offers them first', () {
    final pack = DefaultThemePacks.sky.copyWith(
      palettes: const [
        ThemePaletteOption(id: 'mine', label: 'Mine', accent: Color(0xFF123456)),
      ],
    );
    expect(pack.defaultPalette.id, 'mine');
    expect(pack.selectablePalettes, hasLength(Accents.all.length + 1));
  });

  test('the looks are told apart by what they change', () {
    T of<T>(ThemePack pack, Prop<T> prop) =>
        ThemeResolver.resolve(pack, Brightness.light)(prop);
    expect(of(DefaultThemePacks.neoBrutal, ShapeProps.card), 0);
    expect(of(DefaultThemePacks.neoBrutal, SurfaceProps.shadowBlur), 0);
    expect(of(DefaultThemePacks.fluent, ControlProps.tabs), TabsLook.underline);
    expect(
      of(DefaultThemePacks.cupertino, ShapeProps.corners),
      CornerStyle.smooth,
    );
    expect(of(DefaultThemePacks.cupertino, LayoutProps.titles), TitlePlace.center);
    expect(
      of(DefaultThemePacks.compact, LayoutProps.homeTabs).first,
      FeatureSlots.homeExplore,
    );
    expect(of(DefaultThemePacks.contrast, ColorProps.textContrast), 7);
  });

  test('every named style can start a theme and names no colour', () {
    expect(DesignStyles.of(DesignStyles.names.first).isEmpty, isTrue);
    for (final name in DesignStyles.names) {
      final changes = DesignStyles.of(name);
      expect(DesignStyles.labelOf(name), isNot(name), reason: name);
      for (final path in [...changes.all.keys, ...changes.light.keys]) {
        expect(DesignStyles.isShape(path), isTrue, reason: '$name $path');
      }
      final pack = ThemePack(
        meta: const ThemePackMeta(id: 'x', name: 'x'),
        changes: changes,
      );
      for (final b in Brightness.values) {
        expect(ThemeResolver.resolve(pack, b).findings, isEmpty, reason: name);
      }
    }
  });
}
