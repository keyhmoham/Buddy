import 'dart:convert';

import 'package:buddy/src/design/customization/app_style.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/feature_slots.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/customization/theme_pack_codec.dart';
import 'package:buddy/src/design/customization/theme_ui_spec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemePack _pack(ThemeChanges changes) => ThemePack(
  meta: const ThemePackMeta(id: 'test.mine', name: 'Mine'),
  changes: changes,
);

void main() {
  group('the package', () {
    test('needs a name, an id and the schema this app reads', () {
      expect(
        const ThemePack(meta: ThemePackMeta(id: '', name: 'x')).validate(),
        isNotNull,
      );
      expect(
        const ThemePack(meta: ThemePackMeta(id: 'x', name: '')).validate(),
        isNotNull,
      );
      expect(
        () => ThemePackCodec.decode('{"schema":"other/v9","meta":{},"tokens":{}}'),
        throwsFormatException,
      );
      expect(() => ThemePackCodec.decode('{"meta":{"id":"x"}}'), throwsFormatException);
      expect(ThemePackCodec.tryDecode('no json'), isNull);
    });

    test('says only what it changes, and the few tokens the node asks for', () {
      final json =
          jsonDecode(_pack(ThemeChanges.of([ShapeProps.card.to(12)])).encode())
              as Map;
      expect(json['design'], {
        'version': 2,
        'all': {'shape.card': 12},
      });
      expect((json['tokens'] as Map).keys, ['light', 'dark']);
      expect((json['tokens'] as Map)['light'], {
        'accent': 'ff0d9488',
        'scaffold': 'fff3f3f5',
        'surface': 'ffffffff',
      });
    });

    test('keeps a change this app does not know for the next that does', () {
      final json =
          jsonDecode(_pack(ThemeChanges.of([ShapeProps.card.to(12)])).encode())
              as Map<String, dynamic>;
      ((json['design'] as Map)['all'] as Map)['shape.tail'] = 'curly';
      final pack = ThemePackCodec.fromJson(json);
      expect(pack.toJson()['design'], json['design']);
      final style = ThemeResolver.resolve(pack, Brightness.light);
      expect(style(ShapeProps.card), 12);
      expect(style.findings.single.name, 'shape.tail');
    });

    test('carries what it draws itself', () {
      final pack = DefaultThemePacks.sky.copyWith(
        ui: const ThemeUiSpec(
          disabled: {FeatureSlots.settingsAdvanced, ThemeChromeSlots.feedAssistant},
          surfaces: {
            FeatureSlots.homeYou: ThemeSurfaceSpec(
              slot: FeatureSlots.homeYou,
              mode: ThemeSurfaceMode.after,
              elpian: ThemeElpianSource(inline: {'type': 'Text'}),
            ),
          },
          islands: {
            'island.pulse': ThemeIslandSpec(
              id: 'island.pulse',
              title: 'Pulse',
              placement: ThemeIslandPlacement.homeTab,
              elpian: ThemeElpianSource(code: 'render()'),
            ),
          },
        ),
      );
      final ui = ThemePackCodec.decode(pack.encode()).ui;
      expect(ui.disabled, pack.ui.disabled);
      expect(ui.surfaceFor(FeatureSlots.homeYou)?.mode, ThemeSurfaceMode.after);
      expect(ui.islandFor('island.pulse')?.elpian.hasProgram, isTrue);
    });
  });

  group('its changes', () {
    test('count for everything, one kind of window, or one light', () {
      final changes = ThemeChanges.of(
        [SpaceProps.page.to(16), ShapeProps.card.to(20)],
        dark: [ShapeProps.card.to(8)],
        windows: {
          WindowKind.desktop: [SpaceProps.page.to(32), ShapeProps.card.to(4)],
        },
      );
      double at(Prop<double> p, Brightness b, WindowKind w) =>
          ThemeResolver.resolve(_pack(changes), b, window: w)(p);
      const light = Brightness.light, dark = Brightness.dark;
      expect(at(SpaceProps.page, light, WindowKind.phone), 16);
      expect(at(SpaceProps.page, dark, WindowKind.desktop), 32);
      expect(at(ShapeProps.card, light, WindowKind.desktop), 4);
      // What is said for the light is the last word.
      expect(at(ShapeProps.card, dark, WindowKind.desktop), 8);
    });

    test('can be set, taken back and laid over each other', () {
      var c = const ThemeChanges();
      c = c.put('shape.card', 12);
      c = c.put('shape.card', 4, only: Brightness.dark);
      c = c.put('space.page', 32, on: WindowKind.desktop);
      expect(c.length, 3);
      expect(c.listOf(on: WindowKind.desktop), {'space.page': 32});
      expect(c.put('shape.card', null).all, isEmpty);
      final over = c.merge(ThemeChanges.of([ShapeProps.card.to(30)]));
      expect(over.all, {'shape.card': 30});
      expect(over.dark, {'shape.card': 4});
      expect(ThemeChanges.fromJson(c.toJson()).toJson(), c.toJson());
    });
  });

  group('the accents', () {
    test('a person picks one by id, by colour, or brings their own', () {
      final pack = DefaultThemePacks.sky;
      expect(pack.resolvePalette(paletteId: 'pink').id, 'pink');
      expect(pack.resolvePalette(accent: const Color(0xFF3B82F6)).id, 'blue');
      const own = Color(0xFF123456);
      expect(pack.resolvePalette(accent: own).id, Accents.nearest(own).id);
    });

    test('one can have another shade at night', () {
      const option = ThemePaletteOption(
        id: 'x',
        label: 'X',
        accent: Color(0xFF23409A),
        accentDark: Color(0xFF9DB0F2),
      );
      final back = ThemePaletteOption.fromJson(option.toJson());
      expect(back.forBrightness(Brightness.dark).accent, option.accentDark);
      expect(back.forBrightness(Brightness.light).accent, option.accent);
    });

    test('a theme without accents offers the one it is drawn with', () {
      final pack = _pack(
        ThemeChanges.of([ColorProps.accent.to(const Color(0xFF884422))]),
      );
      expect(pack.defaultPalette.accent, const Color(0xFF884422));
    });
  });

  group('a theme of the first format', () {
    Map<String, dynamic> old(Map<String, dynamic> more) => {
      'schema': themePackSchema,
      'meta': {'id': 'old', 'name': 'Old'},
      'tokens': {
        'light': {'accent': '#336699'},
        'dark': {'accent': '#336699'},
      },
      ...more,
    };

    test('becomes the changes it really asked for', () {
      final pack = ThemePackCodec.fromJson(
        old({
          'tokens': {
            'light': {
              'accent': '#336699',
              'scaffold': '#FFF8E0',
              'radius_card': 12,
              // The default then: its maker never touched it.
              'radius_inner': 20,
            },
            'dark': {
              'accent': '#6699CC',
              'scaffold': '#101010',
              'radius_card': 12,
            },
          },
          'graphics': {'card_borders': true, 'atmosphere': 'mist', 'grain': .4},
          'components': {
            'button': {'shape': 'sharp', 'border_width': 2},
          },
          'shell': {
            'home': {
              'phone_tabs': ['home.explore', 'home.chats', 'home.you'],
            },
          },
          'parts': {
            'overrides': {
              'nav': {'accent': '#4F46E5'},
            },
          },
        }),
      );
      expect(pack.changes.light, {
        'color.accent': '#336699',
        'color.page': '#FFF8E0',
      });
      expect(pack.changes.dark, {
        'color.accent': '#6699CC',
        'color.page': '#101010',
      });
      expect(pack.changes.all, {
        'color.recipe': 'mixed',
        'shape.card': 12,
        'shape.dialog': 12,
        'shape.sheet': 12,
        'shape.line_card': 1,
        'surface.backdrop': 'glow',
        'shape.button': 0,
        'shape.line_button': 2,
        'layout.home_tabs': ['home.explore', 'home.chats', 'home.you'],
        'color.part.nav': '#4F46E5',
      });
      // Written again it is a theme of this format.
      final again = ThemePackCodec.decode(pack.encode());
      expect(again.changes.toJson(), pack.changes.toJson());
    });

    test('that changed nothing but its accent changes nothing else', () {
      expect(ThemePackCodec.fromJson(old({})).changes.toJson(), {
        'version': 2,
        'all': {'color.accent': '#336699'},
      });
    });

    test('with a known language starts from that look', () {
      final pack = ThemePackCodec.fromJson(
        old({
          'language': {'id': 'neo_brutal'},
        }),
      );
      final style = ThemeResolver.resolve(pack, Brightness.light);
      expect(style(ShapeProps.card), 0);
      expect(style.palette.accent, const Color(0xFF336699));
    });
  });
}
