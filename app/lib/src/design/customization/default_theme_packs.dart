import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import 'feature_slots.dart';
import 'props/props.dart';
import 'theme_pack.dart';

/// The themes that come with the app. The first is the app's own design and
/// changes nothing; each of the others is a list of changes to it, exactly
/// like a theme from the store.
abstract final class DefaultThemePacks {
  static const skyId = 'builtin.sky';
  static const paperId = 'builtin.paper';
  static const kashiId = 'builtin.kashi';
  static const contrastId = 'builtin.high_contrast';
  static const compactId = 'builtin.compact';
  static const fluentId = 'builtin.fluent';
  static const neoBrutalId = 'builtin.neo_brutal';
  static const cupertinoId = 'builtin.cupertino';

  /// The one a new session starts with.
  static const defaultPackId = skyId;
  static ThemePack get defaultPack => sky;

  static List<ThemePack> get all => [
    sky,
    paper,
    kashi,
    contrast,
    compact,
    fluent,
    cupertino,
    neoBrutal,
  ];

  static ThemePack byId(String id) => all.firstWhere(
    (pack) => pack.id == id,
    orElse: () => defaultPack,
  );

  static ThemePack get sky => _pack(
    skyId,
    appL10n.sky,
    inLanguage(
      'The design of the app, as it is.',
      'طراحی خود برنامه، همان‌طور که هست.',
    ),
    preview: const [Color(0xFF0D9488), Color(0xFFD5EBE8), Color(0xFFF3F3F5)],
    palettes: [
      _accent('teal', appL10n.teal, 0xFF0D9488),
      _accent('blue', appL10n.blue, 0xFF3B82F6),
      _accent('violet', appL10n.violet, 0xFF8B7BFF),
      _accent('rose', appL10n.rose, 0xFFE11D48),
      _accent('ink', appL10n.ink, 0xFF111827),
    ],
  );

  /// The accent of the Paper theme: a warm grey. Only its hue is used.
  static const taupeAccent = Color(0xFF776E65);

  /// Warm paper: tones of one quiet colour, a thin edge round each card.
  static ThemePack get paper => _pack(
    paperId,
    appL10n.paper,
    appL10n.flatMaterial3ExpressiveWarmPaper,
    preview: const [Color(0xFFF6F1E8), taupeAccent, Color(0xFF1C1916)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.tonal),
        ColorProps.warning.to(const Color(0xFFB45309)),
        TextProps.titleWeight.to(600),
        TextProps.strongWeight.to(500),
        TextProps.titleSpacing.to(-.25),
        ShapeProps.cardLine.to(1),
        SurfaceProps.floatShadow.to(0),
        ShapeProps.floatLine.to(1),
        ChatProps.wall.to(ChatWall.plain),
      ],
      light: [ColorProps.success.to(const Color(0xFF2E7D32))],
      dark: [ColorProps.success.to(const Color(0xFF81C784))],
    ),
    palettes: [
      ThemePaletteOption(
        id: 'taupe',
        label: appL10n.taupe,
        accent: taupeAccent,
        muted: true,
      ),
      _accent('grey', appL10n.grey, 0xFF5E5E5E),
      _accent('ink', appL10n.ink, 0xFF4A433C),
      _accent('red', appL10n.red, 0xFFB3251E),
      _accent('orange', appL10n.orange, 0xFF9A4600),
      _accent('yellow', appL10n.yellow, 0xFF8F4E06),
      _accent('green', appL10n.green, 0xFF006C35),
      _accent('cyan', appL10n.cyan, 0xFF00687C),
      _accent('blue_variant', appL10n.blueVariant, 0xFF006788),
      _accent('blue', appL10n.blue, 0xFF1157CE),
      _accent('purple', appL10n.purple, 0xFF7438D2),
      _accent('baseline', appL10n.baseline, 0xFF6750A4),
      _accent('pink', appL10n.pink, 0xFFB60D6E),
      _accent('grey_variant', appL10n.greyVariant, 0xFF5C5F5E),
      _accent('slate', appL10n.slate, 0xFF4A5D6E),
      _accent('indigo', appL10n.indigo, 0xFF3C4A86),
      _accent('lagoon', appL10n.lagoon, 0xFF1E655F),
      _accent('sage', appL10n.sage, 0xFF5B6A45),
      _accent('clay', appL10n.clay, 0xFF8C4A38),
      _accent('copper', appL10n.copper, 0xFF8A5638),
      _accent('rose', appL10n.rose, 0xFF96485A),
      _accent('plum', appL10n.plum, 0xFF6D4B68),
    ],
  );

  /// The accents of Isfahan's tiles, which every theme here offers.
  static const tileAccents = [
    ThemePaletteOption(
      id: 'lapis',
      label: 'Lapis',
      accent: Color(0xFF23409A),
      accentDark: Color(0xFF9DB0F2),
    ),
    ThemePaletteOption(
      id: 'firoozeh',
      label: 'Firoozeh',
      accent: Color(0xFF0B6B66),
      accentDark: Color(0xFF5CC6BE),
    ),
    ThemePaletteOption(
      id: 'saffron',
      label: 'Saffron',
      accent: Color(0xFF7E5000),
      accentDark: Color(0xFFF0B24A),
    ),
    ThemePaletteOption(
      id: 'anar',
      label: 'Anar',
      accent: Color(0xFFB0362C),
      accentDark: Color(0xFFF08A7E),
    ),
  ];

  /// Isfahan tilework: limestone paper by day, night blue by night, thin
  /// edges, numbers in a fixed width and buttons in the colour of ink.
  static ThemePack get kashi => _pack(
    kashiId,
    appL10n.kashi,
    appL10n.isfahanTileworkColoursLapisFiroozehSaffron,
    preview: const [Color(0xFFF4F1EA), Color(0xFF23409A), Color(0xFF0A1020)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.mixed),
        ColorProps.tint.to(.12),
        TextProps.numberFont.to(AppFont.mono),
        ShapeProps.card.to(20),
        ShapeProps.inner.to(20),
        ShapeProps.control.to(12),
        ShapeProps.small.to(10),
        ShapeProps.button.to(12),
        ShapeProps.chip.to(10),
        ShapeProps.tabs.to(12),
        ShapeProps.bar.to(16),
        ShapeProps.field.to(12),
        ShapeProps.menu.to(16),
        ShapeProps.dialog.to(24),
        ShapeProps.sheet.to(24),
        ShapeProps.bubble.to(16),
        ShapeProps.avatar.to(.5),
        ShapeProps.iconTile.to(.3),
        ShapeProps.cardLine.to(1),
        ShapeProps.floatLine.to(1),
        SurfaceProps.floatShadow.to(0),
        ControlProps.fab.to(ButtonTone.ink),
        ChatProps.wall.to(ChatWall.plain),
      ],
      light: [
        ColorProps.page.to(const Color(0xFFF4F1EA)),
        ColorProps.card.to(const Color(0xFFFBFAF6)),
        ColorProps.field.to(const Color(0xFFECE8DE)),
        ColorProps.ink.to(const Color(0xFF15171C)),
        ColorProps.secondary.to(const Color(0xFF4A4E58)),
        ColorProps.outline.to(const Color(0xFFDDD8CC)),
        ColorProps.divider.to(const Color(0xFFE7E3D9)),
        ColorProps.success.to(const Color(0xFF0B6B66)),
        ColorProps.warning.to(const Color(0xFF7E5000)),
        ColorProps.danger.to(const Color(0xFFB0362C)),
      ],
      dark: [
        ColorProps.page.to(const Color(0xFF0A1020)),
        ColorProps.card.to(const Color(0xFF111A2F)),
        ColorProps.field.to(const Color(0xFF18233D)),
        ColorProps.ink.to(const Color(0xFFE7EBF5)),
        ColorProps.secondary.to(const Color(0xFFA7B1C8)),
        ColorProps.outline.to(const Color(0xFF25314D)),
        ColorProps.divider.to(const Color(0xFF1C2740)),
        ColorProps.success.to(const Color(0xFF5CC6BE)),
        ColorProps.warning.to(const Color(0xFFF0B24A)),
        ColorProps.danger.to(const Color(0xFFF08A7E)),
      ],
    ),
    palettes: const [
      ThemePaletteOption(
        id: 'ink',
        label: 'Ink',
        accent: Color(0xFF15171C),
        accentDark: Color(0xFFE7EBF5),
      ),
      ThemePaletteOption(
        id: 'kaghaz',
        label: 'Kaghaz',
        accent: Color(0xFF5A3E1B),
        accentDark: Color(0xFFD9B98A),
      ),
    ],
  );

  /// Text at 7 to 1, edges round everything, larger targets.
  static ThemePack get contrast => _pack(
    contrastId,
    appL10n.highContrast,
    appL10n.strongerBordersDenserInkReducedGlass,
    preview: const [Color(0xFF000000), Color(0xFFFFFFFF), Color(0xFF1565C0)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.mixed),
        ColorProps.textContrast.to(7),
        ColorProps.shapeContrast.to(4.5),
        TextProps.titleWeight.to(900),
        TextProps.strongWeight.to(800),
        TextProps.mediumWeight.to(600),
        ...corners(12, button: 8),
        ShapeProps.avatar.to(.2),
        ShapeProps.cardLine.to(1.5),
        ShapeProps.buttonLine.to(1.5),
        ShapeProps.fieldLine.to(1.5),
        ShapeProps.chipLine.to(1.5),
        ShapeProps.floatLine.to(1.5),
        ShapeProps.focusLine.to(3),
        SizeProps.target.to(48),
        SizeProps.button.to(48),
        SurfaceProps.floatShadow.to(0),
        ControlProps.quietButton.to(QuietButton.outlined),
        ControlProps.field.to(FieldLook.outlined),
        ControlProps.fab.to(ButtonTone.accent),
        ChatProps.wall.to(ChatWall.plain),
      ],
      light: [
        ColorProps.page.to(const Color(0xFFF5F5F5)),
        ColorProps.card.to(const Color(0xFFFFFFFF)),
        ColorProps.ink.to(const Color(0xFF000000)),
        ColorProps.outline.to(const Color(0xFF5A5A5A)),
        ColorProps.success.to(const Color(0xFF1B5E20)),
        ColorProps.warning.to(const Color(0xFF8A3B00)),
        ColorProps.danger.to(const Color(0xFF9B1414)),
      ],
      dark: [
        ColorProps.page.to(const Color(0xFF000000)),
        ColorProps.card.to(const Color(0xFF121212)),
        ColorProps.ink.to(const Color(0xFFFFFFFF)),
        ColorProps.outline.to(const Color(0xFFA0A0A0)),
        ColorProps.success.to(const Color(0xFF81C784)),
        ColorProps.warning.to(const Color(0xFFFFB74D)),
        ColorProps.danger.to(const Color(0xFFEF9A9A)),
      ],
    ),
    palettes: [
      _accent('blue', appL10n.blue, 0xFF0D47A1, 0xFF90CAF9),
      _accent('ink', appL10n.ink, 0xFF111111, 0xFFF5F5F5),
      _accent('forest', appL10n.forest, 0xFF1B5E20, 0xFFA5D6A7),
      _accent('amber', appL10n.amber, 0xFF8A3B00, 0xFFFFCC80),
    ],
  );

  /// More of everything on one screen; Explore comes first.
  static ThemePack get compact => _pack(
    compactId,
    appL10n.compact,
    appL10n.tighterSpacingSmallerRadiiPhoneTabs,
    preview: const [Color(0xFF5C6BC0), Color(0xFF26A69A), Color(0xFFE8EAF6)],
    changes: ThemeChanges.of([
      TextProps.title.to(22),
      TextProps.heading.to(18),
      TextProps.body.to(14),
      TextProps.rowLine.to(1.4),
      TextProps.readingLine.to(1.4),
      ...corners(16),
      SpaceProps.scale.to(.85),
      SpaceProps.density.to(-1),
      SpaceProps.page.to(12),
      SizeProps.row.to(56),
      SizeProps.avatar.to(38),
      SizeProps.field.to(44),
      SizeProps.tabs.to(32),
      SizeProps.navigation.to(56),
      LayoutProps.homeTabs.to(const [
        FeatureSlots.homeExplore,
        FeatureSlots.homeChats,
        FeatureSlots.homeYou,
      ]),
    ]),
    palettes: [
      _accent('indigo', appL10n.indigo, 0xFF4F46E5, 0xFF818CF8),
      _accent('teal', appL10n.teal, 0xFF0D9488),
      _accent('slate', appL10n.slate, 0xFF334155, 0xFF94A3B8),
      _accent('rose', appL10n.rose, 0xFFE11D48),
    ],
  );

  /// Small corners, edges instead of tone, underlined tabs and a bar at the
  /// edge of the window.
  static ThemePack get fluent => _pack(
    fluentId,
    appL10n.fluent,
    appL10n.sharpIshCornersCompactControlsHighlight,
    preview: const [Color(0xFF0078D4), Color(0xFF106EBE), Color(0xFFF3F2F1)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.mixed),
        TextProps.titleWeight.to(600),
        TextProps.titleSpacing.to(-.2),
        ...corners(8, button: 4),
        ShapeProps.avatar.to(.5),
        ShapeProps.cardLine.to(1),
        ShapeProps.floatLine.to(1),
        SpaceProps.density.to(-1),
        SizeProps.navigation.to(56),
        ControlProps.quietButton.to(QuietButton.outlined),
        ControlProps.field.to(FieldLook.underlined),
        ControlProps.tabs.to(TabsLook.underline),
        ControlProps.press.to(PressLook.fade),
        ControlProps.fab.to(ButtonTone.accent),
        LayoutProps.navigation.to(NavigationLook.attached),
        ChatProps.bar.to(ChatBar.whole),
        ChatProps.wall.to(ChatWall.plain),
        MotionProps.curve.to(MotionCurve.crisp),
        MotionProps.scale.to(.8),
      ],
      light: [
        ColorProps.page.to(const Color(0xFFF3F2F1)),
        ColorProps.card.to(const Color(0xFFFFFFFF)),
      ],
      dark: [
        ColorProps.page.to(const Color(0xFF1F1F1F)),
        ColorProps.card.to(const Color(0xFF292929)),
      ],
    ),
    palettes: [
      _accent('blue', appL10n.blue, 0xFF0078D4, 0xFF4CC2FF),
      _accent('purple', appL10n.purple, 0xFF8764B8, 0xFFB69AE0),
      _accent('green', appL10n.green, 0xFF107C10, 0xFF6CCB5F),
      _accent('orange', appL10n.orange, 0xFFD83B01, 0xFFFF9A66),
    ],
  );

  /// Smooth corners, titles in the middle, a glass bar at the edge, tails on
  /// messages.
  static ThemePack get cupertino => _pack(
    cupertinoId,
    appL10n.cupertino,
    appL10n.iosLikeContinuousCornersAndHighlight,
    preview: const [Color(0xFF007AFF), Color(0xFF34C759), Color(0xFFF2F2F7)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.mixed),
        TextProps.titleSpacing.to(-.4),
        ShapeProps.corners.to(CornerStyle.smooth),
        ...corners(14, button: 12),
        ShapeProps.fab.to(48),
        ShapeProps.tabs.to(10),
        ShapeProps.avatar.to(.5),
        ShapeProps.bubble.to(18),
        SurfaceProps.blur.to(24),
        SurfaceProps.overlayOpacity.to(.92),
        SurfaceProps.barOpacity.to(.8),
        ControlProps.press.to(PressLook.fade),
        LayoutProps.navigation.to(NavigationLook.attached),
        LayoutProps.titles.to(TitlePlace.center),
        ChatProps.tail.to(true),
        ChatProps.bar.to(ChatBar.whole),
        ChatProps.wall.to(ChatWall.plain),
      ],
      light: [
        ColorProps.page.to(const Color(0xFFF2F2F7)),
        ColorProps.card.to(const Color(0xFFFFFFFF)),
        ColorProps.ink.to(const Color(0xFF000000)),
        ColorProps.bubbleIn.to(const Color(0xFFE9E9EB)),
        ColorProps.wall.to(const Color(0xFFFFFFFF)),
      ],
      dark: [
        ColorProps.page.to(const Color(0xFF000000)),
        ColorProps.card.to(const Color(0xFF1C1C1E)),
        ColorProps.ink.to(const Color(0xFFFFFFFF)),
        ColorProps.bubbleIn.to(const Color(0xFF26252A)),
      ],
    ),
    palettes: [
      _accent('blue', appL10n.blue, 0xFF007AFF, 0xFF0A84FF),
      _accent('purple', appL10n.purple, 0xFFAF52DE, 0xFFBF5AF2),
      _accent('pink', appL10n.pink, 0xFFFF2D55, 0xFFFF375F),
      _accent('teal', appL10n.teal, 0xFF30B0C7, 0xFF40C8E0),
      _accent('orange', appL10n.orange, 0xFFFF9500, 0xFFFF9F0A),
    ],
  );

  /// Hard edges, thick lines, shadows with no softness.
  static ThemePack get neoBrutal => _pack(
    neoBrutalId,
    'Neo-brutal',
    appL10n.hardEdgesThickBordersOffsetShadows,
    preview: const [Color(0xFFFFE66D), Color(0xFF1A1A1A), Color(0xFFFF6B6B)],
    changes: ThemeChanges.of(
      [
        ColorProps.recipe.to(PaletteRecipe.mixed),
        ColorProps.tint.to(.4),
        TextProps.titleWeight.to(900),
        TextProps.strongWeight.to(800),
        TextProps.mediumWeight.to(700),
        ...corners(0, button: 0),
        ShapeProps.avatar.to(0),
        ShapeProps.iconTile.to(0),
        ShapeProps.cardLine.to(2),
        ShapeProps.buttonLine.to(2),
        ShapeProps.fieldLine.to(2),
        ShapeProps.chipLine.to(2),
        ShapeProps.floatLine.to(2),
        ShapeProps.focusLine.to(3),
        SpaceProps.between.to(10),
        SurfaceProps.cardShadow.to(1),
        SurfaceProps.buttonShadow.to(1),
        SurfaceProps.floatShadow.to(1),
        SurfaceProps.shadowBlur.to(0),
        SurfaceProps.shadowX.to(4),
        SurfaceProps.shadowY.to(4),
        ControlProps.fab.to(ButtonTone.accent),
        ControlProps.press.to(PressLook.none),
        LayoutProps.list.to(ListLook.apart),
        ChatProps.wall.to(ChatWall.plain),
        MotionProps.scale.to(.6),
      ],
      light: [
        ColorProps.page.to(const Color(0xFFFFF8E7)),
        ColorProps.card.to(const Color(0xFFFFFFFF)),
        ColorProps.ink.to(const Color(0xFF111111)),
        ColorProps.outline.to(const Color(0xFF111111)),
        ColorProps.success.to(const Color(0xFF2E7D32)),
        ColorProps.danger.to(const Color(0xFFC00000)),
      ],
      dark: [
        ColorProps.page.to(const Color(0xFF0D0D0D)),
        ColorProps.card.to(const Color(0xFF1A1A1A)),
        ColorProps.ink.to(const Color(0xFFFAFAFA)),
        ColorProps.outline.to(const Color(0xFFFAFAFA)),
        SurfaceProps.shadowColor.to(const Color(0xFF6B6B6B)),
      ],
    ),
    palettes: [
      _accent('coral', appL10n.coral, 0xFFFF6B6B),
      _accent('yellow', appL10n.yellow, 0xFFFFD500, 0xFFFFE66D),
      _accent('lime', appL10n.lime, 0xFF7FB800, 0xFFB8E63B),
      _accent('magenta', appL10n.magenta, 0xFFFF3D81),
    ],
  );

  /// Every corner of the app from the largest: [card] is the largest one,
  /// [button] that of what is pressed (a pill when not given).
  static List<Change> corners(double card, {double? button}) => [
    ShapeProps.card.to(card),
    ShapeProps.dialog.to(card),
    ShapeProps.sheet.to(card),
    ShapeProps.inner.to((card * .8).roundToDouble()),
    ShapeProps.menu.to((card * .8).roundToDouble()),
    ShapeProps.bubble.to((card * .8).roundToDouble()),
    ShapeProps.bubbleNear.to((card * .25).roundToDouble()),
    ShapeProps.control.to((card * .6).roundToDouble()),
    ShapeProps.field.to((card * .6).roundToDouble()),
    ShapeProps.small.to((card * .5).roundToDouble()),
    ShapeProps.fab.to(button ?? (card * .7).roundToDouble()),
    ShapeProps.fabSmall.to(button ?? (card * .6).roundToDouble()),
    if (button != null) ...[
      ShapeProps.button.to(button),
      ShapeProps.chip.to(button),
      ShapeProps.tabs.to(button),
      ShapeProps.bar.to(card),
    ],
  ];

  static ThemePack _pack(
    String id,
    String name,
    String description, {
    required List<Color> preview,
    ThemeChanges changes = const ThemeChanges(),
    required List<ThemePaletteOption> palettes,
  }) => ThemePack(
    meta: ThemePackMeta(
      id: id,
      name: name,
      description: description,
      author: 'Buddy',
      previewColors: preview,
      builtin: true,
    ),
    changes: changes,
    // Kashi is made of the tiles, so there they come first.
    palettes: id == kashiId
        ? [...tileAccents, ...palettes]
        : [...palettes, ...tileAccents],
  );

  static ThemePaletteOption _accent(
    String id,
    String label,
    int color, [
    int? dark,
  ]) => ThemePaletteOption(
    id: id,
    label: label,
    accent: Color(color),
    accentDark: dark == null ? null : Color(dark),
  );
}
