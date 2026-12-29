import 'package:flutter/widgets.dart';

/// Marks the subtree as content of [showAppSheet]'s frosted chrome.
///
/// Content containers that paint their own glass as a body should pass
/// `embedded: AppSheetScope.inSheetOf(context)` (or an explicit
/// `inBottomSheet` flag) so the sheet owns the frost and the body stays
/// transparent.
class AppSheetScope extends InheritedWidget {
  const AppSheetScope({super.key, this.docked = false, required super.child});

  /// A full-height panel at the side of a wide window, which paints its own
  /// glass as a sheet does but has room for a top that stays.
  final bool docked;

  /// Whether [context] sits inside a [showAppSheet] glass host.
  static bool inSheetOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppSheetScope>() != null;

  /// Whether [context] sits inside a bottom sheet, where what stands around a
  /// list scrolls with it.
  static bool inBottomSheetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSheetScope>()?.docked == false;

  @override
  bool updateShouldNotify(covariant AppSheetScope oldWidget) => docked != oldWidget.docked;
}
