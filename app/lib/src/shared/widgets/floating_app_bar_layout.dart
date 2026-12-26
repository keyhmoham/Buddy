import 'package:flutter/material.dart';
import '../../design/tokens/buddy_tokens.dart';
import '../../design/customization/shell_layout.dart';
import '../../design/customization/theme_ui_spec.dart';

/// Layout numbers for the floating glass [WorkspaceHeader] so every host
/// page can reserve matching top space. Pass [compact] from the same
/// breakpoint the header uses (`width < Breakpoints.expanded`): phones keep a
/// near-edge pill;
/// desktop keeps a wide gutter and caps the pill at [desktopMaxWidth] so it
/// stays compact instead of stretching across the screen.
abstract final class FloatingAppBarLayout {
  /// Inner height of the glass pill (not including outer margins).
  /// Short enough to sit with the other floating sections; the account
  /// avatar ([avatarRadius]) is what sets this.
  static const double height = 48;

  /// Account avatar radius. Smaller than a default [CircleAvatar] so the
  /// pill can stay short.
  static const double avatarRadius = 13;

  /// Small gap under the pill before content feels clear of it.
  static const double contentGap = 8;

  /// Distance from the safe-area top to the pill.
  static double topMargin(bool compact) => compact ? 4 : 20;

  /// Distance from the screen's left/right edges to the pill. Aligns with the
  /// Material 3 page margin; on very wide windows [desktopMaxWidth] absorbs
  /// the extra width instead of stretching the bar.
  static double horizontalMargin(bool compact) => compact ? 16 : 24;

  /// Widest the desktop pill grows. Extra window width stays as side margin.
  static const double desktopMaxWidth = 1200;

  /// Top space hosts should reserve inside scrollable / page content so the
  /// first paint clears the bar; when that content scrolls, it passes under.
  static double contentInset(bool compact) =>
      topMargin(compact) + height + contentGap;

  /// Like [contentInset], but collapses when the active theme disables the
  /// floating workspace header / app bar slot.
  static double contentInsetOf(BuildContext context, bool compact) {
    final ui = BuddyTokens.maybeOf(context)?.ui;
    if (ui != null &&
        (ui.isDisabled(FeatureSlots.workspaceHeader) ||
            ui.isDisabled(ThemeChromeSlots.workspaceHeader) ||
            ui.isDisabled(ThemeChromeSlots.floatingAppBar))) {
      return contentGap;
    }
    return contentInset(compact);
  }

  static EdgeInsets margin(bool compact) => EdgeInsets.fromLTRB(
    horizontalMargin(compact),
    topMargin(compact),
    horizontalMargin(compact),
    0,
  );
}
