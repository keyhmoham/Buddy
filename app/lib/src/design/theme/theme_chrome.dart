import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../tokens/app_shape.dart';
import '../tokens/theme_surface.dart';
import 'shapes.dart';
import 'style_context.dart';
import 'telegram_chat_style.dart';

export 'shapes.dart';
export 'style_context.dart';

/// Ready made pieces of the design for widgets that draw themselves.
extension BuddyThemeX on BuildContext {
  /// The corners of a portrait of [size]: the same shape at every size.
  BorderRadius avatarBorderRadius(double size) => BorderRadius.circular(
    math.max(0, (size * style(ShapeProps.avatar)).roundToDouble()),
  );

  /// The buttons in a bar that is lower than a touch target; the bar around
  /// them takes the touch.
  ButtonStyle barIconButtonStyle({
    double min = 32,
    double iconSize = 18,
    EdgeInsetsGeometry padding = const EdgeInsets.all(4),
  }) => IconButton.styleFrom(
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    minimumSize: Size(min, min),
    padding: padding,
    iconSize: this.iconSize(iconSize),
    shape: style.shape(style(ShapeProps.button)),
  );

  /// Behind an icon that stands at the start of a row or a section.
  Decoration iconWellDecoration({Color? accent, double size = 46}) {
    final a = accent ?? palette.accent;
    return ShapeDecoration(
      color: a.withValues(alpha: .12),
      shape: style.shape((size * style(ShapeProps.iconTile)).roundToDouble()),
    );
  }

  /// Behind a word that says what state something is in.
  Decoration metaChipDecoration({Color? accent}) => ShapeDecoration(
    color: (accent ?? palette.secondary).withValues(alpha: .1),
    shape: style.shape(style(ShapeProps.chip)),
  );
}

abstract final class ThemeChrome {
  // -- The answer to a press ------------------------------------------------

  static InteractiveInkFeatureFactory? splashFactory(BuildContext context) =>
      splashFor(context.style(ControlProps.press));

  static InteractiveInkFeatureFactory? splashFor(PressLook look) =>
      look == PressLook.ripple ? null : NoSplash.splashFactory;

  static Color pressHighlight(BuildContext context, {Color? accent}) =>
      context.style(ControlProps.press) == PressLook.none
      ? Colors.transparent
      : (accent ?? Theme.of(context).colorScheme.primary).withValues(
          alpha: context.style(ControlProps.hover),
        );

  static Color pressSplash(BuildContext context, {Color? accent}) =>
      context.style(ControlProps.press) != PressLook.ripple
      ? Colors.transparent
      : (accent ?? Theme.of(context).colorScheme.primary).withValues(
          alpha: .12,
        );

  // -- Pages and cards ------------------------------------------------------

  /// Whether a page has the glow of the accent behind it.
  static bool paintsAtmosphere(BuildContext context) =>
      context.style(SurfaceProps.backdrop) == Backdrop.glow;

  /// The corners of a card, whatever is in it.
  static BorderRadius cardCorners(BuildContext context) =>
      BorderRadius.circular(AppShape.innerOf(context));

  static Color cardFillColor(
    BuildContext context, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) => ThemeSurface.color(
    context,
    SurfaceRole.card,
    accent: accent,
    selected: selected,
    wash: wash,
  );

  static OutlinedBorder cardShape(
    BuildContext context, {
    Color? accent,
    bool selected = false,
  }) => context.style.shapeOf(
    cardCorners(context),
    side: selected
        ? BorderSide(
            color: (accent ?? context.palette.accent).withValues(alpha: .55),
            width: 1.5,
          )
        : context.style.line(ShapeProps.cardLine),
  );

  static ShapeDecoration cardDecoration(
    BuildContext context, {
    Color? accent,
    bool selected = false,
    bool elevated = false,
    bool wash = false,
    BorderRadius? borderRadius,
  }) => ThemeSurface.decoration(
    context,
    SurfaceRole.card,
    accent: accent,
    selected: selected,
    elevated: elevated,
    wash: wash,
    borderRadius: borderRadius,
  );

  /// The corners and the shadow of a window that floats over the page.
  static BoxDecoration floatingShell(
    BuildContext context, {
    double lift = 0,
    double? radius,
    bool front = false,
  }) => BoxDecoration(
    borderRadius: radius == null
        ? cardCorners(context)
        : BorderRadius.circular(radius),
    boxShadow: context.style.shadow(
      SurfaceProps.floatShadow,
      lift: front ? math.max(lift, 8) : lift,
    ),
  );

  // -- Text -----------------------------------------------------------------

  /// [base] for numbers, times and keys: digits of one width, in the font the
  /// theme has for them.
  static TextStyle numeric(BuildContext context, [TextStyle? base]) {
    final font = context.style(TextProps.numberFont);
    return (base ?? const TextStyle()).copyWith(
      fontFamily: font == context.style(TextProps.font) ? null : font.family,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  // -- Fields ---------------------------------------------------------------

  /// A field that is one line high: a search, a filter.
  static InputDecoration searchDecoration(
    BuildContext context, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool dense = false,
  }) {
    final style = context.style, p = context.palette;
    final height = dense ? 40.0 : style(SizeProps.field);
    // One line of 1.4 high text in the middle of the field.
    final size = style(dense ? TextProps.label : TextProps.body);
    final above = math.max(0.0, (height - size * 1.4) / 2);
    final theme = Theme.of(context).inputDecorationTheme;
    return InputDecoration(
      prefixIcon: prefixIcon,
      prefixIconConstraints: const BoxConstraints(),
      suffixIcon: suffixIcon,
      hintText: hintText,
      hintStyle: TextStyle(color: p.muted),
      hintMaxLines: 1,
      filled: true,
      fillColor: theme.fillColor,
      isDense: true,
      constraints: BoxConstraints(minHeight: height, maxHeight: height),
      contentPadding: EdgeInsetsDirectional.fromSTEB(
        0,
        above,
        suffixIcon == null ? style(SpaceProps.field) : 0,
        above,
      ),
    );
  }

  /// One line of the field a message is written in, with what is round it.
  static double composerHeight(BuildContext context) =>
      context.style(SizeProps.field) + 8;

  /// The box round the field a message is written in.
  static ({Color color, double elevation, BorderRadius radius, EdgeInsets padding})
  inputShell(BuildContext context, {bool elevated = false}) => (
    color: context.surfaceColor(SurfaceRole.overlay),
    elevation: elevated ? 3 : 0,
    radius: BorderRadius.circular(context.style(ShapeProps.field)),
    padding: context.insets(const EdgeInsets.all(11)),
  );

  // -- Messages -------------------------------------------------------------

  /// A message: one flat colour, the corner on the sender's side tight, and a
  /// tail where the theme has one.
  static ShapeDecoration messageBubble(
    BuildContext context, {
    required bool mine,
    bool joinedAbove = false,
    bool joinedBelow = false,
  }) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final style = context.style;
    return ShapeDecoration(
      color: TelegramChat.of(context).bubble(mine),
      shape: TelegramBubbleBorder(
        tailAtRight: mine != rtl,
        joinedAbove: joinedAbove,
        joinedBelow: joinedBelow,
        tight: !style(ChatProps.tail),
        radius: style(ShapeProps.bubble),
        near: style(ShapeProps.bubbleNear),
        side: style.line(ShapeProps.cardLine),
      ),
      shadows: style.shadow(SurfaceProps.cardShadow),
    );
  }

  /// A message outside of a chat's page: in a sheet, a preview, a card.
  static BoxDecoration chatBubble(
    BuildContext context, {
    required bool mine,
    bool continued = false,
    bool agent = false,
  }) {
    final style = context.style, p = context.palette;
    final big = Radius.circular(style(ShapeProps.bubble));
    final tip = Radius.circular(style(ShapeProps.bubbleNear));
    final line = style.line(ShapeProps.cardLine);
    return BoxDecoration(
      color: mine
          ? p.bubbleOut
          : agent
          ? p.ask
          : p.bubbleIn,
      borderRadius: BorderRadiusDirectional.only(
        topStart: !mine && !continued ? tip : big,
        topEnd: mine && !continued ? tip : big,
        bottomStart: big,
        bottomEnd: big,
      ),
      border: line == BorderSide.none ? null : Border.fromBorderSide(line),
    );
  }

  static EdgeInsets chatBubblePadding(BuildContext context) =>
      context.insets(const EdgeInsets.fromLTRB(14, 10, 14, 8));
}
