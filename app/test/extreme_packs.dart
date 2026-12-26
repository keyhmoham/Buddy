import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:buddy/src/design/standards/rule.dart';

/// Two themes that take every prop as far as its rule lets them: all numbers
/// at their least or at their most, and every choice another one than the
/// app's own. If the pages hold with these, they hold with what lies between.
final extremePacks = [
  _pack('least', (r) => r.min),
  _pack('most', (r) => r.max),
];

ThemePack _pack(String id, double Function(RangeRule rule) value) => ThemePack(
  meta: ThemePackMeta(id: 'user.$id', name: id, author: 'test'),
  changes: ThemeChanges.of([
    for (final p in Props.all)
      if (_change(p, value) case final c?) c,
  ]),
);

Change? _change(Prop<Object?> prop, double Function(RangeRule) value) =>
    switch (prop) {
      NumberProp() => prop.to(value(prop.range)),
      FlagProp() => prop.to(!prop.standard),
      ChoiceProp() => Change(
        prop.path,
        prop.values.lastWhere((v) => v != prop.standard).name,
      ),
      OrderProp() => prop.to(prop.standard.reversed.toList()),
      ColorProp() => null,
    };
