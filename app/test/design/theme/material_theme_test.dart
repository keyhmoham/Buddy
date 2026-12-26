import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _theme(List<Change> changes, [Brightness b = Brightness.light]) =>
    AppTheme.fromPack(
      ThemePack(
        meta: const ThemePackMeta(id: 'test.mine', name: 'Mine'),
        changes: ThemeChanges.of(changes),
      ),
      b,
    );

double _corner(ShapeBorder? shape) => (shape! as RoundedRectangleBorder)
    .borderRadius
    .resolve(TextDirection.ltr)
    .topLeft
    .x;

void main() {
  test('the design: pills, soft second buttons, filled fields, no lines', () {
    for (final b in Brightness.values) {
      final t = AppTheme.fromPack(DefaultThemePacks.sky, b);
      final s = t.colorScheme;
      final button = t.filledButtonTheme.style!;
      expect(button.shape!.resolve({}), isA<StadiumBorder>());
      expect(
        t.elevatedButtonTheme.style!.backgroundColor!.resolve({}),
        s.primaryContainer,
      );
      final field = t.inputDecorationTheme;
      expect(field.filled, isTrue);
      expect(field.enabledBorder!.borderSide, BorderSide.none);
      expect(field.focusedBorder!.borderSide.width, 1.5);
      expect(_corner(t.dialogTheme.shape), 28);
      expect(t.textTheme.titleLarge!.fontSize, 20);
      expect(t.textTheme.bodyLarge!.fontSize, 15);
    }
  });

  test('a filled button leaves its colours to Material, so that a tonal one '
      'keeps its own', () {
    expect(
      AppTheme.light.filledButtonTheme.style!.backgroundColor,
      isNull,
    );
  });

  test("Material's own controls follow the theme", () {
    final t = _theme([
      ShapeProps.button.to(6),
      ShapeProps.buttonLine.to(2),
      ShapeProps.chip.to(4),
      ShapeProps.dialog.to(10),
      ShapeProps.menu.to(7),
      ShapeProps.field.to(3),
      SizeProps.button.to(52),
      TextProps.body.to(17),
      TextProps.strongWeight.to(500),
      ControlProps.field.to(FieldLook.outlined),
      ControlProps.quietButton.to(QuietButton.outlined),
      ControlProps.button.to(ButtonTone.ink),
      ControlProps.press.to(PressLook.none),
    ]);
    final button = t.filledButtonTheme.style!;
    expect(_corner(button.shape!.resolve({})), 6);
    expect(button.side!.resolve({})!.width, 2);
    expect(button.minimumSize!.resolve({})!.height, 52);
    expect(button.backgroundColor!.resolve({}), t.colorScheme.onSurface);
    expect(
      t.elevatedButtonTheme.style!.backgroundColor!.resolve({}),
      Colors.transparent,
    );
    expect(_corner(t.chipTheme.shape), 4);
    expect(_corner(t.dialogTheme.shape), 10);
    expect(_corner(t.popupMenuTheme.shape), 7);
    final field = t.inputDecorationTheme;
    expect(field.filled, isFalse);
    expect(
      (field.enabledBorder! as OutlineInputBorder).borderRadius,
      BorderRadius.circular(3),
    );
    expect(field.enabledBorder!.borderSide.width, greaterThan(0));
    expect(t.textTheme.bodyLarge!.fontSize, 17);
    expect(t.textTheme.titleMedium!.fontWeight, FontWeight.w500);
    expect(t.splashFactory, NoSplash.splashFactory);
  });

  test('every kind of corner reaches the controls', () {
    ShapeBorder? of(CornerStyle c) => _theme([
      ShapeProps.corners.to(c),
      ShapeProps.button.to(10),
    ]).filledButtonTheme.style!.shape!.resolve({});
    expect(of(CornerStyle.round), isA<RoundedRectangleBorder>());
    expect(of(CornerStyle.smooth), isA<RoundedSuperellipseBorder>());
    expect(of(CornerStyle.cut), isA<BeveledRectangleBorder>());
  });

  test('a control that waits is quieter but still there', () {
    for (final b in Brightness.values) {
      final t = _theme([ControlProps.disabled.to(0)], b);
      final ink = t.elevatedButtonTheme.style!.foregroundColor!.resolve({
        WidgetState.disabled,
      })!;
      expect(ink.a, greaterThanOrEqualTo(.3));
    }
  });

  test('the Persian font stands behind every style', () {
    for (final pack in DefaultThemePacks.all) {
      final text = AppTheme.fromPack(pack, Brightness.light).textTheme;
      for (final s in [text.titleLarge, text.bodyMedium, text.labelLarge]) {
        expect(s!.fontFamilyFallback, contains('Vazirmatn'), reason: pack.id);
      }
    }
  });
}
