import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../standards/rule.dart';

/// What part of the design a [Prop] belongs to. Themes and the studio list
/// them under these names.
enum PropGroup {
  color('Colours', 'رنگ‌ها'),
  text('Text', 'نوشته'),
  shape('Shape', 'شکل'),
  space('Spacing', 'فاصله‌ها'),
  size('Sizes', 'اندازه‌ها'),
  surface('Surfaces', 'سطح‌ها'),
  controls('Buttons and fields', 'دکمه‌ها و فیلدها'),
  layout('Layout', 'چیدمان'),
  chat('Chats', 'گفتگوها'),
  motion('Movement', 'حرکت');

  const PropGroup(this.en, this.fa);
  final String en;
  final String fa;
  String get label => inLanguage(en, fa);
}

/// One thing about the design a theme can change: its name, the rule it is
/// held to, and what it is when nobody changes it.
///
/// The values of all props without a theme are the design of the app. A theme
/// is a list of changes to them, see `ThemeChanges`.
sealed class Prop<T> {
  const Prop(
    this.path, {
    required this.group,
    required this.rule,
    required this.standard,
    T? dark,
    required this.en,
    required this.fa,
  }) : _dark = dark;

  /// `group.name`, as a theme writes it. Never changes once released.
  final String path;
  final PropGroup group;
  final Rule rule;

  /// The value in the app's own design.
  final T standard;
  final T? _dark;

  T standardIn(Brightness brightness) =>
      brightness == Brightness.dark ? _dark ?? standard : standard;

  final String en;
  final String fa;
  String get label => inLanguage(en, fa);

  /// The value from its settled form (see [Rule.settle]).
  T read(Object settled);

  /// The value as a theme file writes it.
  Object? write(T value);

  /// One change of a theme: this prop, set to [value].
  Change to(T value) => Change(path, write(value));
}

/// The smallest piece of a theme: one prop with a value of its own.
@immutable
class Change {
  const Change(this.path, this.value);
  final String path;
  final Object? value;
}

class NumberProp extends Prop<double> {
  const NumberProp(
    super.path, {
    required super.group,
    required RangeRule super.rule,
    required super.standard,
    super.dark,
    required super.en,
    required super.fa,
  });

  RangeRule get range => rule as RangeRule;

  @override
  double read(Object settled) => settled as double;

  @override
  Object write(double value) =>
      value == value.roundToDouble() ? value.round() : value;
}

class FlagProp extends Prop<bool> {
  const FlagProp(
    super.path, {
    required super.group,
    required FlagRule super.rule,
    required super.standard,
    required super.en,
    required super.fa,
  });

  @override
  bool read(Object settled) => settled as bool;

  @override
  Object write(bool value) => value;
}

/// A colour. Without a value of its own ([standard] is null) it comes from
/// the palette, which draws it from the accent and the grounds.
class ColorProp extends Prop<Color?> {
  const ColorProp(
    super.path, {
    super.group = PropGroup.color,
    required ColorRule super.rule,
    super.standard,
    required super.en,
    required super.fa,
  });

  @override
  Color? read(Object settled) => settled as Color;

  @override
  Object? write(Color? value) => value == null ? null : ColorRule.toHex(value);
}

/// One of a few named ways to do something. Each name is a value of the enum
/// [E], and [names] says what a person reads for it.
class ChoiceProp<E extends Enum> extends Prop<E> {
  ChoiceProp(
    super.path, {
    required super.group,
    required this.values,
    required super.standard,
    required String why,
    required StandardSource source,
    required super.en,
    required super.fa,
    required this.names,
  }) : super(
         rule: ChoiceRule(
           [for (final v in values) v.name],
           why: why,
           source: source,
         ),
       );

  final List<E> values;
  final Map<E, (String, String)> names;

  String nameOf(E value) {
    final n = names[value];
    return n == null ? value.name : inLanguage(n.$1, n.$2);
  }

  @override
  E read(Object settled) => values.byName(settled as String);

  @override
  Object write(E value) => value.name;
}

/// The order of tabs, panes or sections.
class OrderProp extends Prop<List<String>> {
  const OrderProp(
    super.path, {
    super.group = PropGroup.layout,
    required OrderRule super.rule,
    required super.standard,
    required super.en,
    required super.fa,
  });

  OrderRule get order => rule as OrderRule;

  @override
  List<String> read(Object settled) => settled as List<String>;

  @override
  Object write(List<String> value) => value;
}

/// How a movement speeds up and slows down.
enum MotionCurve {
  standard(Curves.easeInOutCubicEmphasized),
  gentle(Curves.easeOutCubic),
  crisp(Curves.easeOutExpo),
  linear(Curves.linear);

  const MotionCurve(this.curve);
  final Curve curve;
}
