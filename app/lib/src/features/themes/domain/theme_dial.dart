import 'dart:ui' show lerpDouble;

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/props/props.dart';

/// One feeling of a design, from 0 to 1, that moves many props together.
///
/// At [rest] everything is as in the app's own design. Whatever a dial writes
/// is held to the standard of each prop, so no position of it can break one.
enum ThemeDial {
  round('Corners', 'گوشه‌ها', 'Sharp', 'تیز', 'Round', 'گرد', .7),
  room('Space', 'فاصله', 'Dense', 'فشرده', 'Airy', 'باز', .5),
  depth('Depth', 'عمق', 'Flat', 'تخت', 'Lifted', 'برجسته', .3),
  glass('Glass', 'شیشه', 'Solid', 'توپر', 'Clear', 'شفاف', 0),
  voice('Voice', 'لحن', 'Quiet', 'آرام', 'Bold', 'پررنگ', .5),
  motion('Movement', 'حرکت', 'Still', 'ساکن', 'Slow', 'آهسته', .6);

  const ThemeDial(
    this._en,
    this._fa,
    this._lowEn,
    this._lowFa,
    this._highEn,
    this._highFa,
    this.rest,
  );

  final String _en, _fa, _lowEn, _lowFa, _highEn, _highFa;
  final double rest;

  String get label => inLanguage(_en, _fa);
  String get low => inLanguage(_lowEn, _lowFa);
  String get high => inLanguage(_highEn, _highFa);

  /// Close enough to [rest] to mean it.
  static const _pull = .035;

  /// Where [style] stands on this dial.
  double read(AppStyle style) => switch (this) {
    round => _share(style(ShapeProps.card), ShapeProps.card.standard),
    room => _between(
      style(SpaceProps.scale),
      SpaceProps.scale.range.min,
      SpaceProps.scale.standard,
      SpaceProps.scale.range.max,
    ),
    depth => _between(
      style(SurfaceProps.floatShadow),
      0,
      SurfaceProps.floatShadow.standardIn(style.brightness),
      _deepest,
    ),
    glass => (1 - style(SurfaceProps.barOpacity)) / (1 - _clearest),
    voice => _between(
      style(TextProps.titleWeight),
      TextProps.titleWeight.range.min,
      TextProps.titleWeight.standard,
      TextProps.titleWeight.range.max,
    ),
    motion => _between(
      style(MotionProps.scale),
      MotionProps.scale.range.min,
      MotionProps.scale.standard,
      MotionProps.scale.range.max,
    ),
  }.clamp(0.0, 1.0).toDouble();

  /// What the props of this dial become at [t]; null is the app's own value.
  Map<Prop<Object?>, double?> at(double t) {
    final still = (t - rest).abs() < _pull;
    return {
      for (final e in _values(t).entries) e.key: still ? null : e.value,
    };
  }

  /// [t], or [rest] when it is next to it.
  double settle(double t) => (t - rest).abs() < _pull ? rest : t;

  static const _deepest = .4, _clearest = .7;

  Map<NumberProp, double> _values(double t) => switch (this) {
    round => {
      for (final p in _corners)
        // What is a pill by itself is one until the corners get small.
        p: p.range.also.contains(p.standard)
            ? (t >= .6 ? p.standard : 24 * t / .6)
            : p.standard * t / rest,
      ShapeProps.avatar: t >= .97 ? .5 : ShapeProps.avatar.standard * t / rest,
      ShapeProps.iconTile:
          t >= .97 ? .5 : ShapeProps.iconTile.standard * t / rest,
    },
    room => {
      SpaceProps.scale: _over(SpaceProps.scale, t),
      SpaceProps.density: _over(SpaceProps.density, t),
      SizeProps.row: _step(t, 54, SizeProps.row.standard, 76),
    },
    depth => {
      SurfaceProps.floatShadow: _step(t, 0, SurfaceProps.floatShadow.standard, _deepest),
      SurfaceProps.cardShadow: _step(t, 0, 0, .16),
      SurfaceProps.buttonShadow: _step(t, 0, 0, .2),
      // Without a shadow an edge says what floats.
      ShapeProps.floatLine: t < .08 ? 1 : 0,
    },
    glass => {
      SurfaceProps.barOpacity: 1 - t * (1 - _clearest),
      SurfaceProps.overlayOpacity: 1 - t * .14,
      SurfaceProps.blur: t * 28,
      SurfaceProps.sheen: t * .5,
    },
    voice => {
      TextProps.titleWeight: _over(TextProps.titleWeight, t),
      TextProps.strongWeight: _step(t, 500, TextProps.strongWeight.standard, 800),
      TextProps.mediumWeight: _step(t, 400, TextProps.mediumWeight.standard, 700),
      TextProps.title: _step(t, 22, TextProps.title.standard, 28),
    },
    motion => {MotionProps.scale: _over(MotionProps.scale, t)},
  };

  static const _corners = <NumberProp>[
    ShapeProps.card, ShapeProps.inner, ShapeProps.control, ShapeProps.small, //
    ShapeProps.button, ShapeProps.chip, ShapeProps.tabs, ShapeProps.bar,
    ShapeProps.field, ShapeProps.menu, ShapeProps.dialog, ShapeProps.sheet,
    ShapeProps.fab, ShapeProps.fabSmall, ShapeProps.bubble,
    ShapeProps.bubbleNear,
  ];

  double _over(NumberProp p, double t) =>
      _step(t, p.range.min, p.standard, p.range.max);

  /// [low] at 0, [middle] at [rest], [high] at 1.
  double _step(double t, double low, double middle, double high) => t <= rest
      ? lerpDouble(low, middle, rest == 0 ? 1 : t / rest)!
      : lerpDouble(middle, high, (t - rest) / (1 - rest))!;

  /// The other way round.
  double _between(double v, double low, double middle, double high) =>
      v <= middle
      ? (middle == low ? rest : (v - low) / (middle - low) * rest)
      : rest + (v - middle) / (high - middle) * (1 - rest);

  double _share(double v, double standard) => v / standard * rest;
}
