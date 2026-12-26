import '../../standards/guard.dart';
import '../../standards/relation.dart';
import '../../standards/rule.dart';
import '../prop.dart';
import 'chat_props.dart';
import 'color_props.dart';
import 'control_props.dart';
import 'layout_props.dart';
import 'motion_props.dart';
import 'shape_props.dart';
import 'size_props.dart';
import 'space_props.dart';
import 'surface_props.dart';
import 'text_props.dart';

export '../prop.dart';
export 'chat_props.dart';
export 'color_props.dart';
export 'control_props.dart';
export 'layout_props.dart';
export 'motion_props.dart';
export 'shape_props.dart';
export 'size_props.dart';
export 'space_props.dart';
export 'surface_props.dart';
export 'text_props.dart';

/// Everything about the design a theme can change.
///
/// A new part of the design becomes part of every theme by being listed here:
/// the package format, the guard, the studio and the assistant all read this
/// list and nothing else.
abstract final class Props {
  static final List<Prop<Object?>> all = List.unmodifiable([
    ...ColorProps.all,
    ...TextProps.all,
    ...ShapeProps.all,
    ...SpaceProps.all,
    ...SizeProps.all,
    ...SurfaceProps.all,
    ...ControlProps.all,
    ...LayoutProps.all,
    ...ChatProps.all,
    ...MotionProps.all,
  ]);

  static final Map<String, Prop<Object?>> byPath = Map.unmodifiable({
    for (final p in all) p.path: p,
  });

  static Iterable<Prop<Object?>> of(PropGroup group) =>
      all.where((p) => p.group == group);

  /// Holds values to the standards: each one by the rule of its prop, and
  /// together by the relations below.
  static final guard = Guard(
    ruleOf: (path) => byPath[path]?.rule,
    relations: _relations,
  );

  static final _relations = <Relation>[
    Ascending(
      [for (final size in TextProps.sizes.reversed) size.path],
      why: 'What leads is never smaller than what it leads.',
      source: StandardSource.platformText,
    ),
    Ascending(
      [
        TextProps.mediumWeight.path,
        TextProps.strongWeight.path,
        TextProps.titleWeight.path,
      ],
      why: 'What leads is never thinner than what it leads.',
      source: StandardSource.platformText,
    ),
    for (final (outer, inner) in [
      (ShapeProps.card, ShapeProps.inner),
      (ShapeProps.inner, ShapeProps.control),
      (ShapeProps.control, ShapeProps.small),
      (ShapeProps.bubble, ShapeProps.bubbleNear),
    ])
      NestedCorners(
        outer.path,
        inner.path,
        why: 'A box inside another is not rounder than the one around it.',
        source: StandardSource.rendering,
      ),
    for (final (part, whole) in [
      (SizeProps.target, SizeProps.bar),
      (SizeProps.avatar, SizeProps.row),
    ])
      FitsIn(
        part.path,
        whole.path,
        why: 'What a bar or a row holds has to fit into it.',
        source: StandardSource.touchTarget,
      ),
    LeavesRoom(
      {
        for (final (space, times) in [
          (SpaceProps.page, 2),
          (SpaceProps.row, 2),
          (SpaceProps.rowGap, 2),
        ])
          space.path: (times: times, least: space.range.min),
      },
      fixed: [SizeProps.avatar.path],
      scale: SpaceProps.scale.path,
      most: 176,
      why:
          'In a window 320 wide the text of a row keeps nearly half of it.',
      source: StandardSource.wcagReflow,
    ),
    _ground(ColorProps.card),
    _ground(ColorProps.card, ratio: 3, from: ColorProps.shapeContrast),
    _ground(ColorProps.page, like: ColorProps.card),
    _ground(ColorProps.soft),
    _ground(ColorProps.ask, like: ColorProps.soft),
    _ground(ColorProps.avatar),
    _ground(ColorProps.warningSoft),
    _ground(ColorProps.bubbleIn),
    _ground(ColorProps.bubbleOut),
    for (final (mark, ground) in [
      (ColorProps.accent, ColorProps.card),
      (ColorProps.icon, ColorProps.card),
      (ColorProps.unread, ColorProps.card),
      (ColorProps.bubbles, ColorProps.bubbleIn),
      (ColorProps.topBar, ColorProps.page),
    ])
      Contrast(
        mark.path,
        [ground.path],
        ratio: 3,
        ratioFrom: ColorProps.shapeContrast.path,
        why: 'A shape that means something needs 3 to 1 against its ground.',
        source: StandardSource.wcagShapes,
      ),
    // A mark and a ground at once: seen on the card first, then read on.
    _ground(ColorProps.unread),
    for (final (ink, grounds) in [
      (ColorProps.ink, [ColorProps.page, ColorProps.card]),
      (ColorProps.secondary, [ColorProps.page, ColorProps.card]),
      (ColorProps.muted, [ColorProps.page, ColorProps.card]),
      (ColorProps.tabInk, [ColorProps.card]),
      (ColorProps.accentText, [ColorProps.page, ColorProps.card]),
      (ColorProps.danger, [ColorProps.card]),
      (ColorProps.onSoft, [ColorProps.soft, ColorProps.ask]),
      (ColorProps.onAvatar, [ColorProps.avatar]),
      (ColorProps.onUnread, [ColorProps.unread]),
      (ColorProps.onWarningSoft, [ColorProps.warningSoft]),
      (ColorProps.onBubbleIn, [ColorProps.bubbleIn]),
      (ColorProps.onBubbleOut, [ColorProps.bubbleOut]),
      (ColorProps.links, [ColorProps.card]),
      (ColorProps.identity, [ColorProps.card]),
      (ColorProps.navigation, [ColorProps.soft]),
    ])
      Contrast(
        ink.path,
        [for (final g in grounds) g.path],
        ratio: 4.5,
        ratioFrom: ColorProps.textContrast.path,
        why: 'Text needs 4.5 to 1 against its ground.',
        source: StandardSource.wcagContrast,
      ),
  ];

  static Ground _ground(
    ColorProp ground, {
    ColorProp? like,
    double ratio = 4.5,
    NumberProp from = ColorProps.textContrast,
  }) => Ground(
    ground.path,
    like: like?.path,
    ratio: ratio,
    ratioFrom: from.path,
    why: 'Grounds that share their text are both light or both dark.',
    source: StandardSource.wcagContrast,
  );
}
