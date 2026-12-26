import 'package:flutter/material.dart';

import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_text.dart';
import '../tokens/design_palette.dart';

/// Sky's look for everything Material draws by itself, so a menu, a dialog or
/// a form matches the pages: three kinds of buttons (filled, soft and plain),
/// 48 high fields, one row, white cards with no edge.
ThemeData skyTheme(ThemeData base, DesignPalette p) {
  final text = base.textTheme;
  final ink = WidgetStatePropertyAll(p.ink);
  const pill = StadiumBorder();
  final label = text.labelLarge!.copyWith(
    fontSize: AppText.label,
    fontWeight: FontWeight.w600,
  );

  // The colours of a filled button stay out of its shared style: a tonal one
  // takes the same style and would lose its own.
  final button = ButtonStyle(
    shape: const WidgetStatePropertyAll(pill),
    minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 18),
    ),
    elevation: const WidgetStatePropertyAll(0),
    textStyle: WidgetStatePropertyAll(label),
    iconSize: const WidgetStatePropertyAll(18),
    visualDensity: VisualDensity.standard,
  );
  final soft = button.copyWith(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled)
          ? p.ink.withValues(alpha: .08)
          : p.soft,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled)
          ? p.ink.withValues(alpha: .38)
          : p.onSoft,
    ),
    side: const WidgetStatePropertyAll(BorderSide.none),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  );

  OutlineInputBorder field([Color? edge, double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppShape.control),
        borderSide: edge == null
            ? BorderSide.none
            : BorderSide(color: edge, width: width),
      );
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

  final menuStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(p.card),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(6),
    shape: WidgetStatePropertyAll(round(AppShape.inner)),
  );
  final row = TextStyle(
    fontSize: AppText.body,
    height: 1.55,
    color: p.ink,
    fontWeight: FontWeight.w600,
  );

  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(style: button),
    elevatedButtonTheme: ElevatedButtonThemeData(style: soft),
    outlinedButtonTheme: OutlinedButtonThemeData(style: soft),
    textButtonTheme: TextButtonThemeData(
      style: button.copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? p.ink.withValues(alpha: .38)
              : p.accentText,
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size.square(44),
        iconSize: 22,
        shape: const CircleBorder(),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(pill),
        side: const WidgetStatePropertyAll(BorderSide.none),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.soft : p.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onSoft : p.tabInk,
        ),
        textStyle: WidgetStatePropertyAll(label),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: 56,
      minLeadingWidth: 24,
      horizontalTitleGap: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      minVerticalPadding: 8,
      titleTextStyle: text.bodyLarge!.merge(row),
      subtitleTextStyle: text.bodySmall!.copyWith(
        height: 1.55,
        color: p.secondary,
      ),
      leadingAndTrailingTextStyle: text.bodySmall!.copyWith(color: p.muted),
      iconColor: p.secondary,
      selectedTileColor: p.soft,
      selectedColor: p.onSoft,
      shape: round(AppShape.control),
    ),
    dividerTheme: DividerThemeData(color: p.divider, space: 1, thickness: 1),
    chipTheme: base.chipTheme.copyWith(
      shape: pill,
      side: WidgetStateBorderSide.resolveWith(
        (s) => BorderSide(
          color: s.contains(WidgetState.selected) ? p.soft : p.outline,
        ),
      ),
      showCheckmark: false,
      labelStyle: label.copyWith(fontWeight: FontWeight.w500, color: p.ink),
      secondaryLabelStyle: label.copyWith(color: p.onSoft),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      backgroundColor: Colors.transparent,
      selectedColor: p.soft,
      secondarySelectedColor: p.soft,
      deleteIconColor: p.secondary,
      iconTheme: IconThemeData(size: 16, color: p.secondary),
      elevation: 0,
      pressElevation: 0,
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      dragHandleSize: const Size(36, 4),
      dragHandleColor: p.grab,
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: p.page,
      elevation: 0,
      shape: round(AppShape.card),
      titleTextStyle: text.titleLarge!.copyWith(color: p.ink),
      contentTextStyle: text.bodyMedium!.copyWith(color: p.secondary),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x331D3C39),
      shape: round(AppShape.inner),
      textStyle: text.bodyLarge!.copyWith(color: p.ink),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.bodyLarge!.copyWith(
          color: s.contains(WidgetState.disabled) ? p.muted : p.ink,
        ),
      ),
      iconColor: p.ink,
      iconSize: 20,
    ),
    menuTheme: MenuThemeData(style: menuStyle),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        foregroundColor: ink,
        iconColor: ink,
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(menuStyle: menuStyle),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: round(AppShape.control),
      contentTextStyle: text.bodyMedium!.copyWith(
        color: base.colorScheme.onInverseSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: round(AppShape.inner),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      hintStyle: text.bodyLarge!.copyWith(color: p.muted),
      labelStyle: text.bodyLarge!.copyWith(color: p.secondary),
      helperStyle: text.bodySmall!.copyWith(color: p.secondary),
      errorStyle: text.bodySmall!.copyWith(color: p.danger),
      prefixIconColor: p.secondary,
      suffixIconColor: p.secondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: field(),
      enabledBorder: field(),
      disabledBorder: field(),
      focusedBorder: field(p.accent),
      errorBorder: field(p.danger, 1),
      focusedErrorBorder: field(p.danger),
    ),
    badgeTheme: base.badgeTheme.copyWith(
      backgroundColor: p.unread,
      textColor: p.onUnread,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          Icon(AppIcons.chevronBack, size: 22, color: p.ink),
      closeButtonIconBuilder: (_) =>
          Icon(AppIcons.close, size: 22, color: p.ink),
    ),
    tabBarTheme: base.tabBarTheme.copyWith(
      labelStyle: label.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelStyle: label.copyWith(fontWeight: FontWeight.w500),
    ),
  );
}
