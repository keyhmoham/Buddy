import 'package:flutter/material.dart';

import '../standards/guard.dart';
import '../tokens/design_palette.dart';
import 'props/props.dart';
import 'theme_pack.dart';
import 'theme_resolver.dart';
import 'theme_ui_spec.dart';

/// The design as it is right now: the app's own, with the changes of the
/// theme that is on, held to the standards.
///
/// Widgets read it one prop at a time: `context.style(ShapeProps.card)`.
@immutable
class AppStyle extends ThemeExtension<AppStyle> {
  const AppStyle({
    required this.pack,
    required this.brightness,
    required this.window,
    required this.palette,
    required this.values,
    this.findings = const [],
  });

  /// The theme this comes from.
  final ThemePack pack;
  String get themeId => pack.id;

  final Brightness brightness;
  final WindowKind window;
  final DesignPalette palette;

  /// What differs from the app's own design, by the path of the prop.
  final Map<String, Object?> values;

  /// Where the theme asked for something the standards do not allow, and what
  /// it got instead.
  final List<Finding> findings;

  /// What the theme draws itself, and how it names things for mini apps.
  ThemeUiSpec get ui => pack.ui;
  ThemeBridges get bridges => pack.bridges;

  bool get dark => brightness == Brightness.dark;

  /// The value of [prop].
  T call<T>(Prop<T> prop) {
    final v = values[prop.path];
    return v == null ? prop.standardIn(brightness) : prop.read(v);
  }

  /// The accent of one place of the app: its own, or the accent.
  Color accentOf(ColorProp part) => call(part) ?? palette.accent;

  static AppStyle? maybeOf(BuildContext context) =>
      Theme.of(context).extension<AppStyle>();

  static AppStyle of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppStyle>() ?? standard(theme.brightness);
  }

  /// The app's own design, for a widget that stands outside the app.
  static AppStyle standard(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static final _light = ThemeResolver.standard(Brightness.light);
  static final _dark = ThemeResolver.standard(Brightness.dark);

  @override
  AppStyle copyWith() => this;

  @override
  AppStyle lerp(AppStyle? other, double t) =>
      other == null || t < .5 ? this : other;
}
