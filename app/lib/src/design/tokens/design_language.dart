import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/theme_pack.dart';
import 'shadow_recipe.dart';
import 'control_recipe.dart';

/// First-class design language for a theme pack.
///
/// Presets cover mainstream systems; `custom` (or any unknown id) uses the
/// recipes in this object as the source of truth so modern/custom languages
/// can reshape every control family without shipping Dart.
@immutable
class DesignLanguage {
  const DesignLanguage({
    this.id = materialExpressive,
    this.label = 'Material Expressive',
    this.button = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.solid,
      radius: 999,
      paddingH: 20,
      paddingV: 14,
      ink: InkKind.ripple,
    ),
    this.chip = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.tonal,
      radius: 999,
      paddingH: 6,
      paddingV: 6,
      ink: InkKind.ripple,
    ),
    this.input = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.tonal,
      radius: 16,
      borderWidth: 0,
      ink: InkKind.none,
    ),
    this.card = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.solid,
      radius: 20,
      borderWidth: 1,
      borderAlpha: 0.28,
      elevation: 0,
      accentRole: AccentRole.surface,
    ),
    this.sheet = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.glass,
      radius: 24,
      elevation: 0,
    ),
    this.fab = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.solid,
      radius: 16,
      elevation: 3,
      ink: InkKind.ripple,
    ),
    this.navPill = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.glass,
      radius: 999,
      elevation: 0,
    ),
    this.dialog = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.glass,
      radius: 28,
    ),
    this.menu = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.glass,
      radius: 16,
      borderWidth: 1,
      borderAlpha: 0.4,
    ),
    this.chatBubble = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.tonal,
      radius: 20,
      paddingH: 14,
      paddingV: 10,
    ),
    this.panelHeader = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.glass,
      radius: 20,
    ),
    this.toggle = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.solid,
      radius: 999,
      borderWidth: 0,
      ink: InkKind.ripple,
      minHeight: 32,
    ),
    this.slider = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.solid,
      radius: 999,
      borderWidth: 0,
      elevation: 1,
      minHeight: 4,
    ),
    this.avatar = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.tonal,
      radius: 999,
    ),
    this.listTile = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.tonal,
      radius: 12,
      paddingH: 12,
      paddingV: 10,
      ink: InkKind.ripple,
    ),
    this.badge = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.solid,
      radius: 999,
      paddingH: 6,
      paddingV: 2,
    ),
    this.tooltip = const ControlRecipe(
      shape: ShapeKind.rounded,
      fill: FillKind.solid,
      radius: 8,
      paddingH: 10,
      paddingV: 6,
      elevation: 4,
    ),
    this.tab = const ControlRecipe(
      shape: ShapeKind.stadium,
      fill: FillKind.tonal,
      radius: 999,
      paddingH: 14,
      paddingV: 8,
    ),
    this.divider = const ControlRecipe(
      shape: ShapeKind.sharp,
      fill: FillKind.solid,
      radius: 0,
      borderWidth: 1,
      borderAlpha: 0.35,
      minHeight: 1,
    ),
    this.extras = const {},
    this.shadow = const ShadowRecipe(),
    this.interaction = const InteractionRecipe(),
    this.iconSize = 22,
    this.controlHeight = 48,
    this.denseControlHeight = 40,
  });

  static const materialExpressive = 'material_expressive';
  static const material = 'material';
  static const fluent = 'fluent';
  static const cupertino = 'cupertino';
  static const glass = 'glass';
  static const flat = 'flat';
  static const neoBrutal = 'neo_brutal';
  static const denseModern = 'dense_modern';
  static const custom = 'custom';

  final String id;
  final String label;
  final ControlRecipe button;
  final ControlRecipe chip;
  final ControlRecipe input;
  final ControlRecipe card;
  final ControlRecipe sheet;
  final ControlRecipe fab;
  final ControlRecipe navPill;
  final ControlRecipe dialog;
  final ControlRecipe menu;
  final ControlRecipe chatBubble;
  final ControlRecipe panelHeader;

  /// Switch / checkbox / radio selection controls.
  final ControlRecipe toggle;

  /// Continuous value controls (slider / linear progress).
  final ControlRecipe slider;
  final ControlRecipe avatar;
  final ControlRecipe listTile;
  final ControlRecipe badge;
  final ControlRecipe tooltip;
  final ControlRecipe tab;
  final ControlRecipe divider;

  /// Arbitrary extra slots (`components`-style overrides at language level).
  final Map<String, ControlRecipe> extras;
  final ShadowRecipe shadow;
  final InteractionRecipe interaction;
  final double iconSize;
  final double controlHeight;
  final double denseControlHeight;

  ControlRecipe recipeFor(String slot) {
    final known = switch (slot) {
      'button' || 'filled_button' || 'outlined_button' => button,
      'chip' => chip,
      'input' || 'field' => input,
      'card' => card,
      'sheet' || 'bottom_sheet' => sheet,
      'fab' => fab,
      'nav_pill' || 'navPill' => navPill,
      'dialog' => dialog,
      'menu' || 'popup' => menu,
      'chat_bubble' || 'chatBubble' => chatBubble,
      'panel_header' || 'panelHeader' => panelHeader,
      'toggle' ||
      'switch' ||
      'checkbox' ||
      'radio' ||
      'selection' =>
        toggle,
      'slider' || 'progress' || 'progress_indicator' => slider,
      'avatar' => avatar,
      'list_tile' || 'listTile' || 'tile' => listTile,
      'badge' => badge,
      'tooltip' => tooltip,
      'tab' || 'tabs' => tab,
      'divider' => divider,
      _ => null,
    };
    if (known != null) return known;
    return extras[slot] ?? card;
  }

  /// Merge a component override onto the language default for [slot].
  ControlRecipe resolve(String slot, ComponentStyle? override) {
    final base = recipeFor(slot);
    if (override == null) return base;
    return base.mergeStyle(override);
  }

  DesignLanguage copyWith({
    String? id,
    String? label,
    ControlRecipe? button,
    ControlRecipe? chip,
    ControlRecipe? input,
    ControlRecipe? card,
    ControlRecipe? sheet,
    ControlRecipe? fab,
    ControlRecipe? navPill,
    ControlRecipe? dialog,
    ControlRecipe? menu,
    ControlRecipe? chatBubble,
    ControlRecipe? panelHeader,
    ControlRecipe? toggle,
    ControlRecipe? slider,
    ControlRecipe? avatar,
    ControlRecipe? listTile,
    ControlRecipe? badge,
    ControlRecipe? tooltip,
    ControlRecipe? tab,
    ControlRecipe? divider,
    Map<String, ControlRecipe>? extras,
    ShadowRecipe? shadow,
    InteractionRecipe? interaction,
    double? iconSize,
    double? controlHeight,
    double? denseControlHeight,
  }) =>
      DesignLanguage(
        id: id ?? this.id,
        label: label ?? this.label,
        button: button ?? this.button,
        chip: chip ?? this.chip,
        input: input ?? this.input,
        card: card ?? this.card,
        sheet: sheet ?? this.sheet,
        fab: fab ?? this.fab,
        navPill: navPill ?? this.navPill,
        dialog: dialog ?? this.dialog,
        menu: menu ?? this.menu,
        chatBubble: chatBubble ?? this.chatBubble,
        panelHeader: panelHeader ?? this.panelHeader,
        toggle: toggle ?? this.toggle,
        slider: slider ?? this.slider,
        avatar: avatar ?? this.avatar,
        listTile: listTile ?? this.listTile,
        badge: badge ?? this.badge,
        tooltip: tooltip ?? this.tooltip,
        tab: tab ?? this.tab,
        divider: divider ?? this.divider,
        extras: extras ?? this.extras,
        shadow: shadow ?? this.shadow,
        interaction: interaction ?? this.interaction,
        iconSize: iconSize ?? this.iconSize,
        controlHeight: controlHeight ?? this.controlHeight,
        denseControlHeight: denseControlHeight ?? this.denseControlHeight,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'button': button.toJson(),
        'chip': chip.toJson(),
        'input': input.toJson(),
        'card': card.toJson(),
        'sheet': sheet.toJson(),
        'fab': fab.toJson(),
        'nav_pill': navPill.toJson(),
        'dialog': dialog.toJson(),
        'menu': menu.toJson(),
        'chat_bubble': chatBubble.toJson(),
        'panel_header': panelHeader.toJson(),
        'toggle': toggle.toJson(),
        'slider': slider.toJson(),
        'avatar': avatar.toJson(),
        'list_tile': listTile.toJson(),
        'badge': badge.toJson(),
        'tooltip': tooltip.toJson(),
        'tab': tab.toJson(),
        'divider': divider.toJson(),
        if (extras.isNotEmpty)
          'extras': {for (final e in extras.entries) e.key: e.value.toJson()},
        'shadow': shadow.toJson(),
        'interaction': interaction.toJson(),
        'icon_size': iconSize,
        'control_height': controlHeight,
        'dense_control_height': denseControlHeight,
      };

  factory DesignLanguage.fromJson(Map<String, dynamic> json) {
    final id = '${json['id'] ?? materialExpressive}';
    final preset = presetOf(id);
    ControlRecipe read(String key, ControlRecipe fallback) => json[key] is Map
        ? ControlRecipe.fromJson(
            Map<String, dynamic>.from(json[key] as Map), fallback)
        : fallback;
    final extras = <String, ControlRecipe>{};
    final extrasRaw = json['extras'];
    if (extrasRaw is Map) {
      for (final e in extrasRaw.entries) {
        if (e.value is Map) {
          extras['${e.key}'] = ControlRecipe.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          );
        }
      }
    }
    return DesignLanguage(
      id: id,
      label: '${json['label'] ?? preset.label}',
      button: read('button', preset.button),
      chip: read('chip', preset.chip),
      input: read('input', preset.input),
      card: read('card', preset.card),
      sheet: read('sheet', preset.sheet),
      fab: read('fab', preset.fab),
      navPill: read('nav_pill', preset.navPill),
      dialog: read('dialog', preset.dialog),
      menu: read('menu', preset.menu),
      chatBubble: read('chat_bubble', preset.chatBubble),
      panelHeader: read('panel_header', preset.panelHeader),
      toggle: read('toggle', preset.toggle),
      slider: read('slider', preset.slider),
      avatar: read('avatar', preset.avatar),
      listTile: read('list_tile', preset.listTile),
      badge: read('badge', preset.badge),
      tooltip: read('tooltip', preset.tooltip),
      tab: read('tab', preset.tab),
      divider: read('divider', preset.divider),
      extras: extras.isEmpty ? preset.extras : extras,
      shadow: json['shadow'] is Map
          ? ShadowRecipe.fromJson(
              Map<String, dynamic>.from(json['shadow'] as Map))
          : preset.shadow,
      interaction: json['interaction'] is Map
          ? InteractionRecipe.fromJson(
              Map<String, dynamic>.from(json['interaction'] as Map))
          : preset.interaction,
      iconSize: parseDouble(json['icon_size'], preset.iconSize),
      controlHeight: parseDouble(json['control_height'], preset.controlHeight),
      denseControlHeight:
          parseDouble(json['dense_control_height'], preset.denseControlHeight),
    );
  }

  /// Named presets. Unknown ids start from Material Expressive so custom
  /// packs can override only the recipes they care about.
  static DesignLanguage presetOf(String id) => switch (id) {
        material => DesignLanguage(
            id: material,
            label: appL10n.material3,
            button: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 20,
              paddingH: 24,
              paddingV: 12,
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 8,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 12,
              borderWidth: 1,
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 16,
              borderWidth: 1,
              borderAlpha: 0.22,
              elevation: 0,
              accentRole: AccentRole.surface,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 16,
              elevation: 3,
            ),
            navPill: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 16,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 16,
              ink: InkKind.ripple,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.solid,
              radius: 999,
              minHeight: 4,
            ),
            chatBubble: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 16,
              paddingH: 14,
              paddingV: 10,
              accentRole: AccentRole.surface,
            ),
          ),
        fluent => DesignLanguage(
            id: fluent,
            label: appL10n.fluent,
            button: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              paddingH: 16,
              paddingV: 10,
              ink: InkKind.highlight,
              motion: ControlMotion(
                durationMs: 120,
                curve: MotionCurveKind.decelerate,
                pressScale: 0.98,
                hoverLift: 1,
              ),
              typography: ControlTypography(weight: 600, size: 13),
              states: ControlStates(
                hovered: ControlStateStyle(elevation: 2),
                pressed: ControlStateStyle(elevation: 0, scale: 0.98),
                disabled: ControlStateStyle(opacity: 0.4),
              ),
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.outline,
              radius: 4,
              borderWidth: 1,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              borderWidth: 1,
              borderAlpha: 0.55,
              effects: ControlEffects(focusRing: 2, focusRingAlpha: 0.45),
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              elevation: 0,
              borderWidth: 1,
              borderAlpha: 0.22,
              accentRole: AccentRole.surface,
              motion: ControlMotion(hoverLift: 1, durationMs: 160),
            ),
            sheet: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              elevation: 2,
            ),
            navPill: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 4,
            ),
            dialog: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              elevation: 8,
            ),
            menu: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              elevation: 4,
              borderWidth: 1,
              borderAlpha: 0.25,
            ),
            chatBubble: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              borderWidth: 1,
              borderAlpha: 0.2,
              paddingH: 12,
              paddingV: 8,
            ),
            panelHeader: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              borderWidth: 1,
              borderAlpha: 0.2,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 2,
              borderWidth: 1,
              borderAlpha: 0.4,
              ink: InkKind.highlight,
              minHeight: 20,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 2,
              minHeight: 4,
              elevation: 0,
            ),
            avatar: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 4,
            ),
            shadow: const ShadowRecipe(blur: 12, y: 4, alpha: 0.18),
            interaction: const InteractionRecipe(
              ink: InkKind.highlight,
              pressScale: 0.98,
            ),
            controlHeight: 32,
            denseControlHeight: 28,
            iconSize: 16,
          ),
        cupertino => DesignLanguage(
            id: cupertino,
            label: appL10n.cupertino,
            button: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 12,
              paddingH: 18,
              paddingV: 12,
              ink: InkKind.highlight,
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.tonal,
              radius: 999,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 10,
              borderWidth: 0,
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 14,
              elevation: 0,
              borderWidth: 0,
              accentRole: AccentRole.surface,
            ),
            sheet: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 14,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.solid,
              radius: 999,
            ),
            navPill: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.tonal,
              radius: 999,
            ),
            dialog: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 14,
            ),
            chatBubble: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 18,
              paddingH: 14,
              paddingV: 10,
              accentRole: AccentRole.surface,
            ),
            panelHeader: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 14,
              accentRole: AccentRole.surface,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.solid,
              radius: 999,
              ink: InkKind.highlight,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.solid,
              radius: 999,
              minHeight: 4,
            ),
            interaction: const InteractionRecipe(
              ink: InkKind.highlight,
              pressScale: 0.97,
            ),
            controlHeight: 44,
            denseControlHeight: 36,
          ),
        glass => DesignLanguage(
            id: glass,
            label: appL10n.glass,
            button: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.glass,
              radius: 999,
              borderWidth: 1,
              borderAlpha: 0.35,
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.glass,
              radius: 999,
              borderWidth: 1,
              borderAlpha: 0.3,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.glass,
              radius: 18,
              borderWidth: 1,
              borderAlpha: 0.25,
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.glass,
              radius: 28,
              borderWidth: 1,
              borderAlpha: 0.4,
            ),
            sheet: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.glass,
              radius: 28,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 18,
              elevation: 3,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.glass,
              radius: 999,
              borderWidth: 1,
              borderAlpha: 0.35,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.stadium,
              fill: FillKind.glass,
              radius: 999,
              minHeight: 6,
            ),
            shadow: const ShadowRecipe(blur: 24, y: 10, alpha: 0.16),
          ),
        flat => DesignLanguage(
            id: flat,
            label: appL10n.flat,
            button: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              elevation: 0,
              ink: InkKind.highlight,
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 6,
              elevation: 0,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              borderWidth: 1,
              borderAlpha: 0.35,
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 12,
              elevation: 0,
              borderWidth: 1,
              borderAlpha: 0.25,
            ),
            sheet: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 12,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 12,
              elevation: 0,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              borderWidth: 1,
              borderAlpha: 0.35,
              ink: InkKind.highlight,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 4,
              minHeight: 4,
              elevation: 0,
            ),
            shadow: const ShadowRecipe(blur: 0, y: 0, alpha: 0),
            interaction: const InteractionRecipe(ink: InkKind.highlight),
          ),
        neoBrutal => const DesignLanguage(
            id: neoBrutal,
            label: 'Neo-brutal',
            button: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
              paddingH: 18,
              paddingV: 12,
              elevation: 0,
              ink: InkKind.none,
              motion: ControlMotion(
                durationMs: 90,
                curve: MotionCurveKind.linear,
                pressScale: 0.97,
              ),
              effects: ControlEffects(focusRing: 0),
              typography: ControlTypography(
                weight: 800,
                letterSpacing: 0.2,
                allCaps: true,
              ),
              states: ControlStates(
                pressed: ControlStateStyle(scale: 0.96, elevation: 0),
                hovered: ControlStateStyle(glow: 0),
                selected: ControlStateStyle(
                  accentRole: AccentRole.secondary,
                  borderWidth: 3,
                ),
              ),
            ),
            chip: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.outline,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
            ),
            input: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
            ),
            card: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
              elevation: 0,
            ),
            sheet: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
            ),
            fab: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
            ),
            navPill: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
            ),
            dialog: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
            ),
            menu: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
            ),
            chatBubble: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.tonal,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
              paddingH: 14,
              paddingV: 10,
            ),
            panelHeader: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
            ),
            toggle: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
              ink: InkKind.none,
              minHeight: 28,
            ),
            slider: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.solid,
              radius: 0,
              borderWidth: 2,
              borderAlpha: 1,
              minHeight: 8,
              elevation: 0,
            ),
            avatar: ControlRecipe(
              shape: ShapeKind.sharp,
              fill: FillKind.tonal,
              radius: 0,
            ),
            shadow: ShadowRecipe(blur: 0, y: 4, x: 4, alpha: 1, hard: true),
            interaction: InteractionRecipe(
              ink: InkKind.none,
              pressScale: 0.99,
            ),
            controlHeight: 48,
          ),
        denseModern => DesignLanguage(
            id: denseModern,
            label: appL10n.denseModern,
            button: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 10,
              paddingH: 14,
              paddingV: 8,
            ),
            chip: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 8,
              paddingH: 8,
              paddingV: 4,
            ),
            input: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 10,
            ),
            card: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 14,
              elevation: 0,
              borderWidth: 1,
              borderAlpha: 0.28,
            ),
            sheet: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 16,
            ),
            fab: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 12,
            ),
            navPill: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.tonal,
              radius: 12,
            ),
            toggle: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 10,
              ink: InkKind.ripple,
              minHeight: 28,
            ),
            slider: const ControlRecipe(
              shape: ShapeKind.rounded,
              fill: FillKind.solid,
              radius: 8,
              minHeight: 3,
            ),
            controlHeight: 40,
            denseControlHeight: 32,
            iconSize: 18,
          ),
        custom => DesignLanguage(
            id: custom,
            label: appL10n.custom,
          ),
        _ => const DesignLanguage(),
      };

  static List<DesignLanguage> get presets => [
        presetOf(materialExpressive),
        presetOf(material),
        presetOf(fluent),
        presetOf(cupertino),
        presetOf(glass),
        presetOf(flat),
        presetOf(neoBrutal),
        presetOf(denseModern),
        presetOf(custom),
      ];
}

