import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../layout/app_layout.dart';
import '../standards/contrast.dart';
import '../tokens/app_icons.dart';
import '../tokens/design_palette.dart';
import '../tokens/theme_surface.dart';
import 'theme_chrome.dart';

/// The look of everything Material draws by itself, so that a menu, a dialog
/// or a form matches the pages.
///
/// There is one of these for all themes. What a theme changes, it changes in
/// the [AppStyle] this is made from.
ThemeData materialTheme(AppStyle style) => _MaterialTheme(style).build();

class _MaterialTheme {
  _MaterialTheme(this.style);

  final AppStyle style;
  late final DesignPalette p = style.palette;
  late final ColorScheme scheme = _scheme();
  late final TextTheme text = _text();

  /// The words on buttons, tabs and chips.
  late final TextStyle label = text.labelLarge!;
  late final double k = style(SpaceProps.scale);
  late final double wait = style(ControlProps.disabled);
  late final InteractiveInkFeatureFactory? splash = ThemeChrome.splashFor(
    style(ControlProps.press),
  );

  double icon(double size) => size * style(SizeProps.icons);

  ThemeData build() {
    final density = style(SpaceProps.density);
    final base = ThemeData(
      useMaterial3: true,
      brightness: style.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.page,
      applyElevationOverlayColor: false,
      textTheme: text,
      extensions: [style],
      visualDensity: VisualDensity(horizontal: density, vertical: density),
      splashFactory: splash,
    );
    return _bars(_boxes(_controls(base)));
  }

  // -- Colours --------------------------------------------------------------

  ColorScheme _scheme() {
    final seeded = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: style.brightness,
      surface: p.card,
    );
    Color step(double a) =>
        Color.alphaBlend(p.ink.withValues(alpha: a), p.card);
    final tint = style.dark ? .26 : .14;
    Color wash(Color c) => Color.alphaBlend(c.withValues(alpha: tint), p.card);
    Color on(Color ground, Color ink) => readableOn(ground, ink, 4.5);
    final done = wash(p.success), wrong = wash(p.danger);
    return p.inScheme(
      seeded.copyWith(
        secondary: p.accent,
        onSecondary: on(p.accent, seeded.onSecondary),
        tertiary: readableOn(p.card, p.success, 3),
        onTertiary: on(p.success, seeded.onTertiary),
        tertiaryContainer: done,
        onTertiaryContainer: on(done, p.success),
        errorContainer: wrong,
        onErrorContainer: on(wrong, p.danger),
        surfaceTint: Colors.transparent,
        surfaceContainerLow: step(style.dark ? .04 : .03),
        surfaceContainer: step(style.dark ? .06 : .045),
        surfaceContainerHighest: step(style.dark ? .10 : .07),
      ),
    );
  }

  // -- Text -----------------------------------------------------------------

  TextTheme _text() {
    final base = (style.dark ? ThemeData.dark() : ThemeData.light()).textTheme;
    final titles = fontWeight(style(TextProps.titleWeight));
    final strong = fontWeight(style(TextProps.strongWeight));
    final family = style(TextProps.font).family;
    final heading = style(TextProps.headingLine);
    final reading = style(TextProps.readingLine);
    TextStyle of(
      TextStyle? s,
      NumberProp size,
      double height, {
      FontWeight? weight,
      NumberProp spacing = TextProps.textSpacing,
    }) => s!.copyWith(
      fontFamily: family,
      fontSize: style(size),
      height: height,
      fontWeight: weight,
      letterSpacing: style(spacing),
    );
    TextStyle title(TextStyle? s, NumberProp size) => of(
      s,
      size,
      heading,
      weight: titles,
      spacing: TextProps.titleSpacing,
    );
    // Six sizes for the whole app; Material's names stand for them.
    return base
        .copyWith(
          displaySmall: title(base.displaySmall, TextProps.title),
          headlineLarge: title(base.headlineLarge, TextProps.title),
          headlineMedium: title(base.headlineMedium, TextProps.title),
          headlineSmall: title(base.headlineSmall, TextProps.title),
          titleLarge: title(base.titleLarge, TextProps.heading),
          titleMedium: of(
            base.titleMedium,
            TextProps.lead,
            heading + .05,
            weight: strong,
          ),
          titleSmall: of(
            base.titleSmall,
            TextProps.body,
            heading + .05,
            weight: strong,
          ),
          bodyLarge: of(base.bodyLarge, TextProps.body, reading),
          bodyMedium: of(base.bodyMedium, TextProps.body, reading),
          bodySmall: of(base.bodySmall, TextProps.label, reading - .05),
          labelLarge: of(
            base.labelLarge,
            TextProps.label,
            1.35,
            weight: strong,
          ),
          labelMedium: of(base.labelMedium, TextProps.small, 1.35),
          labelSmall: of(base.labelSmall, TextProps.small, 1.35),
        )
        // The Persian font of the app backs up every style, those of chips,
        // buttons and bars too (they are made from this). A style without it
        // makes the web build fetch another one after the first frame, and a
        // chip measured before that font arrives cuts its text off.
        .apply(fontFamilyFallback: const ['Vazirmatn']);
  }

  // -- Buttons, fields and choices ------------------------------------------

  WidgetStateProperty<Color?> ink(Color color, {bool ground = false}) =>
      WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? p.ink.withValues(alpha: ground ? .08 : wait)
            : color,
      );

  ThemeData _controls(ThemeData base) {
    final line = style.line(ShapeProps.buttonLine);
    final shape = style.shape(style(ShapeProps.button), side: line);
    final shadow = style(SurfaceProps.buttonShadow) > 0;
    // The colours of a filled button stay out of its shared style: a tonal
    // one takes the same style and would lose its own.
    final button = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      side: line == BorderSide.none ? null : WidgetStatePropertyAll(line),
      minimumSize: WidgetStatePropertyAll(
        Size.square(style(SizeProps.button)),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: style(SpaceProps.button) * k),
      ),
      elevation: WidgetStatePropertyAll(shadow ? 2 : 0),
      textStyle: WidgetStatePropertyAll(label),
      iconSize: WidgetStatePropertyAll(icon(18)),
      visualDensity: VisualDensity.standard,
      splashFactory: splash,
    );
    final soft = button.copyWith(
      backgroundColor: ink(p.soft, ground: true),
      foregroundColor: ink(p.onSoft),
      side: WidgetStatePropertyAll(line),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    );
    final plain = button.copyWith(
      foregroundColor: ink(p.accentText),
      side: const WidgetStatePropertyAll(BorderSide.none),
      elevation: const WidgetStatePropertyAll(0),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12 * k)),
    );
    final outlined = button.copyWith(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: ink(p.ink),
      side: WidgetStatePropertyAll(
        line == BorderSide.none ? BorderSide(color: p.outline) : line,
      ),
      elevation: const WidgetStatePropertyAll(0),
    );
    final quiet = switch (style(ControlProps.quietButton)) {
      QuietButton.soft => soft,
      QuietButton.outlined => outlined,
      QuietButton.plain => plain,
    };
    final (fill, onFill) = switch (style(ControlProps.button)) {
      ButtonTone.accent => (null, null),
      ButtonTone.soft => (p.soft, p.onSoft),
      ButtonTone.ink => (p.ink, p.card),
    };
    final filled = fill == null
        ? button
        : button.copyWith(
            backgroundColor: ink(fill, ground: true),
            foregroundColor: ink(onFill!),
          );
    final chipLabel = label.copyWith(
      fontWeight: fontWeight(style(TextProps.mediumWeight)),
      color: p.ink,
    );
    final chipLine = style(ShapeProps.chipLine);
    final primary = p.accent;
    WidgetStateProperty<Color?> overlay = WidgetStateProperty.resolveWith((s) {
      if (style(ControlProps.press) == PressLook.none) {
        return Colors.transparent;
      }
      final a = s.contains(WidgetState.pressed)
          ? .12
          : s.contains(WidgetState.hovered) || s.contains(WidgetState.focused)
          ? style(ControlProps.hover)
          : 0.0;
      return scheme.primary.withValues(alpha: a);
    });
    return base.copyWith(
      filledButtonTheme: FilledButtonThemeData(style: filled),
      elevatedButtonTheme: ElevatedButtonThemeData(style: quiet),
      outlinedButtonTheme: OutlinedButtonThemeData(style: quiet),
      textButtonTheme: TextButtonThemeData(style: plain),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size.square(style(SizeProps.target)),
          iconSize: icon(22),
          shape: style.shape(
            style(ShapeProps.button) >= 99 ? 999 : style(ShapeProps.button),
          ),
          splashFactory: splash,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          side: WidgetStatePropertyAll(line),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.soft : p.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onSoft : p.tabInk,
          ),
          textStyle: WidgetStatePropertyAll(label),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: style.shape(style(ShapeProps.chip)),
        side: WidgetStateBorderSide.resolveWith(
          (s) => chipLine <= 0
              ? BorderSide.none
              : BorderSide(
                  color: s.contains(WidgetState.selected) ? p.soft : p.outline,
                  width: chipLine,
                ),
        ),
        showCheckmark: false,
        labelStyle: chipLabel,
        secondaryLabelStyle: label.copyWith(color: p.onSoft),
        padding: EdgeInsets.symmetric(horizontal: 6 * k, vertical: 5 * k),
        backgroundColor: chipLine <= 0 ? p.ask : Colors.transparent,
        selectedColor: p.soft,
        secondarySelectedColor: p.soft,
        deleteIconColor: p.secondary,
        iconTheme: IconThemeData(size: icon(16), color: p.secondary),
        elevation: 0,
        pressElevation: 0,
      ),
      inputDecorationTheme: _field(),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) {
          final c = s.contains(WidgetState.selected) ? primary : p.switchOff;
          return s.contains(WidgetState.disabled)
              ? c.withValues(alpha: wait)
              : c;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        overlayColor: overlay,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: style.shape(style(ShapeProps.small).clamp(0, 4)),
        side: BorderSide(color: scheme.outline, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        overlayColor: overlay,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.outline,
        ),
        overlayColor: overlay,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: .12),
        trackShape: const RoundedRectSliderTrackShape(),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14.4),
        valueIndicatorShape: const PaddleSliderValueIndicatorShape(),
        showValueIndicator: ShowValueIndicator.onlyForDiscrete,
        // ignore: deprecated_member_use
        year2023: false,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: p.track,
        circularTrackColor: p.track,
        linearMinHeight: 4,
        // ignore: deprecated_member_use
        year2023: false,
        borderRadius: BorderRadius.circular(999),
      ),
      floatingActionButtonTheme: _fab(),
    );
  }

  InputDecorationTheme _field() {
    final look = style(ControlProps.field);
    final corners = BorderRadius.circular(style(ShapeProps.field));
    final drawn = style(ShapeProps.fieldLine);
    // Outlined and underlined fields always have their line.
    final width = look == FieldLook.filled || drawn > 0 ? drawn : 1.0;
    InputBorder edge([Color? color, double w = 0]) {
      final side = w <= 0 || color == null
          ? BorderSide.none
          : BorderSide(color: color, width: w);
      return look == FieldLook.underlined
          ? UnderlineInputBorder(
              borderRadius: BorderRadius.vertical(top: corners.topLeft),
              borderSide: side,
            )
          : OutlineInputBorder(borderRadius: corners, borderSide: side);
    }

    final focus = style(ShapeProps.focusLine).clamp(1, 6).toDouble();
    return InputDecorationTheme(
      filled: look != FieldLook.outlined,
      fillColor: look == FieldLook.outlined ? Colors.transparent : p.field,
      hintStyle: text.bodyLarge!.copyWith(color: p.muted),
      labelStyle: text.bodyLarge!.copyWith(color: p.secondary),
      helperStyle: text.bodySmall!.copyWith(color: p.secondary),
      errorStyle: text.bodySmall!.copyWith(color: p.danger),
      prefixIconColor: p.secondary,
      suffixIconColor: p.secondary,
      contentPadding: EdgeInsets.symmetric(
        horizontal: style(SpaceProps.field) * k,
        vertical: (style(SizeProps.field) - 22) / 2,
      ),
      border: edge(p.outline, width),
      enabledBorder: edge(p.outline, width),
      disabledBorder: edge(p.divider, width),
      focusedBorder: edge(p.accent, focus),
      errorBorder: edge(p.danger, width > 1 ? width : 1),
      focusedErrorBorder: edge(p.danger, focus),
    );
  }

  FloatingActionButtonThemeData _fab() {
    final (fill, ink) = style.fabColors;
    return FloatingActionButtonThemeData(
      backgroundColor: fill,
      foregroundColor: ink,
      focusColor: ink.withValues(alpha: .12),
      hoverColor: ink.withValues(alpha: style(ControlProps.hover)),
      splashColor: ink.withValues(alpha: .12),
      elevation: 3,
      focusElevation: 3,
      hoverElevation: 4,
      highlightElevation: 3,
      disabledElevation: 0,
      shape: style.shape(
        style(ShapeProps.fab),
        side: style.line(ShapeProps.buttonLine),
      ),
      extendedIconLabelSpacing: 10,
      extendedPadding: const EdgeInsetsDirectional.only(start: 12, end: 16),
      extendedTextStyle: label.copyWith(
        fontWeight: fontWeight(style(TextProps.titleWeight)),
      ),
    );
  }

  // -- Cards, menus, dialogs and sheets -------------------------------------

  ThemeData _boxes(ThemeData base) {
    final edge = style.line(ShapeProps.floatLine);
    final menu = style.shape(style(ShapeProps.menu), side: edge);
    final shadow =
        style(SurfaceProps.shadowColor) ?? const Color(0xFF1D3C39);
    final menuStyle = MenuStyle(
      backgroundColor: WidgetStatePropertyAll(p.card),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(6),
      shape: WidgetStatePropertyAll(menu),
    );
    final rowText = TextStyle(
      fontSize: style(TextProps.body),
      height: style(TextProps.rowLine),
      color: p.ink,
      fontWeight: fontWeight(style(TextProps.strongWeight)),
    );
    final sheet = Radius.circular(style(ShapeProps.sheet));
    return base.copyWith(
      listTileTheme: ListTileThemeData(
        minTileHeight: style(SizeProps.row) - 8,
        minLeadingWidth: 24,
        horizontalTitleGap: style(SpaceProps.rowGap) * k,
        contentPadding: EdgeInsets.symmetric(
          horizontal: style(SpaceProps.row) * k,
        ),
        minVerticalPadding: 8 * k,
        titleTextStyle: text.bodyLarge!.merge(rowText),
        subtitleTextStyle: text.bodySmall!.copyWith(
          height: style(TextProps.rowLine),
          color: p.secondary,
        ),
        leadingAndTrailingTextStyle: text.bodySmall!.copyWith(color: p.muted),
        iconColor: p.secondary,
        selectedTileColor: p.soft,
        selectedColor: p.onSoft,
        shape: style.shape(style(ShapeProps.control)),
      ),
      dividerTheme: DividerThemeData(color: p.divider, space: 1, thickness: 1),
      cardTheme: CardThemeData(
        color: ThemeSurface.colorIn(style, SurfaceRole.card),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: style.shape(
          style(ShapeProps.inner),
          side: style.line(ShapeProps.cardLine),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.page,
        surfaceTintColor: Colors.transparent,
        barrierColor: p.barrier,
        elevation: 0,
        shape: style.shape(style(ShapeProps.dialog), side: edge),
        titleTextStyle: text.titleLarge!.copyWith(color: p.ink),
        contentTextStyle: text.bodyMedium!.copyWith(color: p.secondary),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20) * k,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: p.barrier,
        showDragHandle: true,
        dragHandleSize: Size(style(SizeProps.handleWidth), 4),
        dragHandleColor: p.grab,
        shape: style.shapeOf(BorderRadius.vertical(top: sheet)),
        elevation: 0,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrimColor: p.barrier,
        shape: style.shapeOf(
          BorderRadius.horizontal(
            right: Radius.circular(style(ShapeProps.inner)),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: shadow.withValues(alpha: .2),
        shape: menu,
        textStyle: text.bodyLarge!.copyWith(color: p.ink),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.bodyLarge!.copyWith(
            color: s.contains(WidgetState.disabled) ? p.muted : p.ink,
          ),
        ),
        iconColor: p.ink,
        iconSize: icon(20),
      ),
      menuTheme: MenuThemeData(style: menuStyle),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(text.bodyLarge),
          foregroundColor: WidgetStatePropertyAll(p.ink),
          iconColor: WidgetStatePropertyAll(p.ink),
          minimumSize: WidgetStatePropertyAll(
            Size(0, style(SizeProps.button)),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(menuStyle: menuStyle),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: style.shape(style(ShapeProps.control)),
        contentTextStyle: text.bodyMedium!.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: ShapeDecoration(
          color: scheme.inverseSurface,
          shape: style.shape(style(ShapeProps.control)),
        ),
        textStyle: label.copyWith(
          color: scheme.onInverseSurface,
          fontSize: style(TextProps.small),
          fontWeight: fontWeight(style(TextProps.mediumWeight)),
        ),
      ),
    );
  }

  // -- Bars -----------------------------------------------------------------

  ThemeData _bars(ThemeData base) => base.copyWith(
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          Icon(AppIcons.chevronBack, size: icon(22), color: p.ink),
      closeButtonIconBuilder: (_) =>
          Icon(AppIcons.close, size: icon(22), color: p.ink),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: p.unread,
      textColor: p.onUnread,
      padding: EdgeInsets.symmetric(horizontal: 5 * k),
      largeSize: 18,
      smallSize: 8,
      textStyle: label.copyWith(
        fontSize: style(TextProps.small),
        height: 1.2,
        fontWeight: fontWeight(style(TextProps.titleWeight)),
      ),
      alignment: AlignmentDirectional.topEnd,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.page,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      // 12 above the bar and 8 under it.
      toolbarHeight: style(SizeProps.bar) + 20 * k,
      centerTitle: style(LayoutProps.titles) == TitlePlace.center,
      titleTextStyle: text.titleLarge!.copyWith(color: p.ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      elevation: 0,
      height: style(SizeProps.navigation),
      indicatorColor: p.soft,
      indicatorShape: style.shape(style(ShapeProps.tabs)),
      labelBehavior: switch (style(LayoutProps.navigationNames)) {
        NavigationNames.always =>
          NavigationDestinationLabelBehavior.alwaysShow,
        NavigationNames.chosen =>
          NavigationDestinationLabelBehavior.onlyShowSelected,
        NavigationNames.never =>
          NavigationDestinationLabelBehavior.alwaysHide,
      },
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.page,
      elevation: 0,
      minWidth: AppLayout.navigationRailWidth,
      minExtendedWidth: AppLayout.extendedNavigationRailWidth,
      useIndicator: true,
      indicatorColor: p.soft,
      selectedIconTheme: IconThemeData(size: icon(24), color: p.onSoft),
      unselectedIconTheme: IconThemeData(size: icon(24), color: p.secondary),
      selectedLabelTextStyle: label.copyWith(
        fontWeight: fontWeight(style(TextProps.mediumWeight)),
        color: p.ink,
      ),
      unselectedLabelTextStyle: label.copyWith(
        fontWeight: fontWeight(style(TextProps.mediumWeight)),
        color: p.secondary,
      ),
      indicatorShape: style.shape(style(ShapeProps.tabs)),
    ),
    tabBarTheme: base.tabBarTheme.copyWith(
      labelStyle: label.copyWith(
        fontWeight: fontWeight(style(TextProps.titleWeight)),
      ),
      unselectedLabelStyle: label.copyWith(
        fontWeight: fontWeight(style(TextProps.mediumWeight)),
      ),
      splashFactory: splash,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(8),
      radius: const Radius.circular(4),
      crossAxisMargin: 2,
      mainAxisMargin: 2,
      thumbColor: WidgetStateProperty.resolveWith((s) {
        final alpha = s.contains(WidgetState.dragged)
            ? .65
            : s.contains(WidgetState.hovered)
            ? .5
            : .32;
        return p.secondary.withValues(alpha: alpha);
      }),
    ),
  );
}

extension StyleFab on AppStyle {
  /// What a floating button is filled with, and the ink on it.
  (Color fill, Color ink) get fabColors => switch (this(ControlProps.fab)) {
    _ when this(ColorProps.fab) != null => (
      this(ColorProps.fab)!,
      readableOn(this(ColorProps.fab)!, palette.onUnread, 4.5),
    ),
    ButtonTone.accent => (palette.unread, palette.onUnread),
    ButtonTone.soft => (palette.soft, palette.onSoft),
    ButtonTone.ink => (palette.ink, palette.card),
  };
}
