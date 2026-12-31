import 'package:flutter/widgets.dart';

import '../../design/customization/feature_slots.dart';
import '../../design/layout/app_layout.dart';
import '../../design/layout/breakpoints.dart';
import '../../shared/navigation/app_paths.dart';

/// The parts of the app the rail leads to. [theme] stands for a tab that a
/// theme pack adds to a phone's home.
enum AppSection {
  chats(AppPaths.chats, FeatureSlots.homeChats),
  explore(AppPaths.explore, FeatureSlots.homeExplore),
  settings(AppPaths.settings, FeatureSlots.homeYou),
  theme('/tabs', '');

  const AppSection(this.path, this.slot);

  /// Where it starts.
  final String path;

  /// What a theme calls its tab.
  final String slot;
}

/// How the places of the app share the window.
enum PlaceLayout {
  /// One page at a time, over the tabs of the home.
  phone,

  /// One page at a time, beside the rail.
  single,

  /// The list of the part of the app, with what was opened from it beside it.
  split;

  static PlaceLayout of(BuildContext window, AppSection section) {
    final size = MediaQuery.sizeOf(window);
    final width = AppWindowClass.fromWidth(size.width);
    if (!width.hasNavigationRail) return phone;
    if (AppHeightClass.fromHeight(size.height).isCompact) return single;
    return switch (section) {
          // Chats has a list that stays readable when it is narrow.
          AppSection.chats => size.width - AppLayout.navigationRailWidth >= 720,
          AppSection.explore || AppSection.settings => width.hasSupportingPane,
          AppSection.theme => false,
        }
        ? split
        : single;
  }
}

/// Which place of the app an address is.
@immutable
class AppPlace {
  const AppPlace._(this.section, this.address, {required this.isRoot, this.isStart = false});

  /// An address without a part of the app is where the app starts: in Chats on
  /// a [phone], in Explore on a wide window.
  factory AppPlace.of(Uri address, {required bool phone}) {
    final segments = address.pathSegments;
    final first = segments.isEmpty ? '' : '/${segments.first}';
    final section = AppSection.values.where((s) => s.path == first).firstOrNull;
    if (section == null) {
      final start = phone ? AppSection.chats : AppSection.explore;
      return AppPlace._(start, Uri(path: start.path), isRoot: segments.isEmpty, isStart: true);
    }
    return AppPlace._(section, address, isRoot: segments.length == (section == AppSection.theme ? 2 : 1));
  }

  final AppSection section;
  final Uri address;

  /// It is the list of its part of the app, with nothing opened from it.
  final bool isRoot;

  /// The address names no part of the app: it is where the app starts.
  final bool isStart;

  /// The tab a phone's home shows for it, by the name a theme knows it by.
  String get slot => section == AppSection.theme ? address.pathSegments.elementAtOrNull(1) ?? '' : section.slot;

  /// The list of its part of the app, as it was asked for.
  Uri get root => section == AppSection.theme || address.path == section.path
      ? address
      : Uri(path: section.path, queryParameters: address.hasQuery ? address.queryParameters : null);

  /// Whether [path] belongs to a part of the app, and does not open over it.
  static bool has(String path) =>
      path == AppPaths.home || AppSection.values.any((s) => path == s.path || path.startsWith('${s.path}/'));
}

/// Tells the pages of a place how they are laid out: beside their list a page
/// has no way back, for the list is there.
class PlaceScope extends InheritedWidget {
  const PlaceScope({super.key, required this.layout, required super.child});
  final PlaceLayout layout;

  static PlaceLayout of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlaceScope>()?.layout ?? PlaceLayout.phone;

  static bool isSplit(BuildContext context) => of(context) == PlaceLayout.split;

  @override
  bool updateShouldNotify(PlaceScope oldWidget) => layout != oldWidget.layout;
}
