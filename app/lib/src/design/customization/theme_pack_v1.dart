import 'package:flutter/material.dart';

import '../standards/rule.dart';
import 'design_styles.dart';
import 'feature_slots.dart';
import 'props/props.dart';
import 'theme_changes.dart';

/// The changes in a theme written before themes were lists of changes.
///
/// Those files say everything, also what their maker never touched, so a
/// value that was the default then is left out. What had no effect in the app
/// (grain, bloom, gradients of controls …) has nothing to become.
ThemeChanges changesOfV1(Map<String, dynamic> json) {
  final tokens = _map(json['tokens']);
  final graphics = _map(json['graphics']);
  final style = DesignStyles.of('${_map(json['language'])['id'] ?? ''}');

  final light = _tokens(_map(tokens['light'])), dark = _tokens(_map(tokens['dark']));
  // What is the same in both is said once.
  final both = <Change>[
    for (final c in light)
      if (dark.any((d) => d.path == c.path && '${d.value}' == '${c.value}')) c,
  ];
  bool shared(Change c) => both.any((b) => b.path == c.path);

  return style.merge(
    ThemeChanges.of(
      [
        // Only a theme with grounds of its own needs its colours mixed.
        if ([...light, ...dark].any(
          (c) =>
              c.path == ColorProps.page.path || c.path == ColorProps.card.path,
        ))
          ColorProps.recipe.to(PaletteRecipe.mixed),
        ...both,
        if (graphics['card_borders'] == true) ShapeProps.cardLine.to(1),
        if (const {'sky', 'mist'}.contains(graphics['atmosphere']))
          SurfaceProps.backdrop.to(Backdrop.glow),
        if (graphics['halo_style'] == 'ring')
          SurfaceProps.avatarRing.to(AvatarRing.colours),
        if (graphics['halo_style'] == 'solid')
          SurfaceProps.avatarRing.to(AvatarRing.line),
        ..._components(_map(json['components'])),
        ..._shell(_map(json['shell'])),
        ..._parts(_map(json['parts'])),
      ],
      light: [for (final c in light) if (!shared(c)) c],
      dark: [for (final c in dark) if (!shared(c)) c],
    ),
  );
}

/// A token of the old format: its new prop, and what it was by default.
const _numbers = <String, (List<NumberProp>, double)>{
  'radius_card': ([ShapeProps.card, ShapeProps.dialog, ShapeProps.sheet], 28),
  'radius_inner': ([ShapeProps.inner, ShapeProps.menu, ShapeProps.bubble], 20),
  'radius_control': ([ShapeProps.control, ShapeProps.field], 16),
  'radius_fab': ([ShapeProps.fab], 16),
  'radius_fab_small': ([ShapeProps.fabSmall], 12),
  'density': ([SpaceProps.density], 0),
  'spacing_scale': ([SpaceProps.scale], 1),
  'title_weight': ([TextProps.titleWeight], 800),
  'label_weight': ([TextProps.strongWeight], 700),
  'letter_spacing_title': ([TextProps.titleSpacing], -.35),
  'motion_scale': ([MotionProps.scale], 1),
  'nav_height': ([SizeProps.navigation], 66),
  'overlay_alpha': ([SurfaceProps.overlayOpacity], .82),
  'blur_sigma': ([SurfaceProps.blur], 18),
};

const _colors = <String, ColorProp>{
  'accent': ColorProps.accent,
  'secondary_accent': ColorProps.secondaryAccent,
  'scaffold': ColorProps.page,
  'surface': ColorProps.card,
  'input_fill': ColorProps.field,
  'barrier': ColorProps.barrier,
  'success': ColorProps.success,
  'warning': ColorProps.warning,
  'danger': ColorProps.danger,
};

List<Change> _tokens(Map<String, dynamic> t) => [
  for (final MapEntry(key: name, value: prop) in _colors.entries)
    if (_color(t[name]) case final c?) prop.to(c),
  for (final MapEntry(key: name, value: (props, before)) in _numbers.entries)
    if (t[name] case final num n when (n - before).abs() > 1e-6)
      for (final p in props) p.to(n.toDouble()),
  if (t['font_family'] == 'IBMPlexMono') TextProps.font.to(AppFont.mono),
  if (t['reduce_motion'] == true) MotionProps.scale.to(0),
];

/// What a control of the old format could change that could be seen.
const _slots = <String, (NumberProp corner, NumberProp? line)>{
  'button': (ShapeProps.button, ShapeProps.buttonLine),
  'chip': (ShapeProps.chip, ShapeProps.chipLine),
  'input': (ShapeProps.field, ShapeProps.fieldLine),
  'card': (ShapeProps.inner, ShapeProps.cardLine),
  'sheet': (ShapeProps.sheet, null),
  'dialog': (ShapeProps.dialog, null),
  'menu': (ShapeProps.menu, null),
  'fab': (ShapeProps.fab, null),
  'nav_pill': (ShapeProps.tabs, null),
  'panel_header': (ShapeProps.bar, null),
  'chat_bubble': (ShapeProps.bubble, null),
};

List<Change> _components(Map<String, dynamic> components) => [
  for (final MapEntry(key: name, value: (corner, line)) in _slots.entries)
    if (_map(components[name]) case final c when c.isNotEmpty) ...[
      if (c['radius'] case final num r) corner.to(r.toDouble()),
      if (c['shape'] == 'sharp') corner.to(0),
      if (c['shape'] == 'stadium') corner.to(999),
      if ((line, c['border_width']) case (final l?, final num w))
        l.to(w.toDouble()),
    ],
];

List<Change> _shell(Map<String, dynamic> shell) {
  List<Change> order(OrderProp prop, Object? raw) {
    if (raw is! List || raw.isEmpty) return const [];
    final asked = [for (final e in raw) '$e'];
    return prop.order.same(asked, prop.standard) ? const [] : [prop.to(asked)];
  }

  return [
    ...order(LayoutProps.homeTabs, _map(shell['home'])['phone_tabs']),
    // The order of the settings was asked for in these files and never used.
    ...order(LayoutProps.profileEntries, _profileOfV1(shell)),
  ];
}

/// The entries these files know, with the ones that were always there.
List<String>? _profileOfV1(Map<String, dynamic> shell) {
  final raw = _map(shell['profile'])['entries'];
  if (raw is! List || raw.isEmpty) return null;
  final asked = {for (final e in raw) '$e'};
  const fixed = {
    FeatureSlots.profileSettings,
    FeatureSlots.profileDevices,
    FeatureSlots.profileDeveloper,
  };
  return [
    for (final id in FeatureSlots.profile)
      if (asked.contains(id) || fixed.contains(id)) id,
    for (final id in asked)
      if (id.startsWith('island.')) id,
  ];
}

List<Change> _parts(Map<String, dynamic> parts) {
  if (parts['unified'] == true) return const [];
  final overrides = _map(parts['overrides']);
  return [
    for (final MapEntry(key: name, :value) in overrides.entries)
      for (final prop in ColorProps.parts)
        if (prop.path == 'color.part.$name')
          if (_color(_map(value)['accent']) case final c?) prop.to(c),
  ];
}

Color? _color(Object? raw) => raw is String ? ColorRule.parseHex(raw) : null;

Map<String, dynamic> _map(Object? raw) =>
    raw is Map ? Map<String, dynamic>.from(raw) : const {};
