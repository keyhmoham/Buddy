import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../theme/style_context.dart';
import 'adaptive_sheet.dart';
import 'app_dialog.dart';
import 'app_sheet.dart';
import 'docked_panel.dart';

/// What a [PanelPage] is on a window with no room for a panel.
enum NarrowPanel {
  /// The whole screen, with the way back in its bar.
  page,

  /// A bottom sheet over the page behind it.
  sheet,

  /// A sheet that opens at two thirds of the screen, all of it when pulled up.
  lowSheet,

  /// A sheet for the screen of another machine, which is touched itself: only
  /// the handle moves the sheet.
  screen,
}

/// A page with an address that opens over a place of the app: on a wide window
/// a panel at its side, on a phone what [narrow] says.
///
/// The same as `showPageOrDock` and `showFloatingPanel`, for a page the router
/// keeps.
class PanelPage<T> extends Page<T> {
  const PanelPage({
    required this.child,
    this.width = 560,
    this.edge = DockedEdge.trailing,
    this.narrow = NarrowPanel.page,
    this.barrierLabel = 'Close panel',
    super.key,
    super.name,
    super.arguments,
  });

  final Widget child;

  /// How wide the panel is.
  final double width;
  final DockedEdge edge;
  final NarrowPanel narrow;
  final String barrierLabel;

  @override
  Route<T> createRoute(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
      return DockedPanelRoute<T>(
        context: context,
        settings: this,
        width: width,
        edge: edge,
        barrierLabel: barrierLabel,
        builder: (_) => const _PageChild(),
      );
    }
    return switch (narrow) {
      NarrowPanel.page => FullPageRoute<T>(this),
      NarrowPanel.sheet => appSheetRoute<T>(context, const _PageChild(), settings: this, heightFactor: .94),
      NarrowPanel.lowSheet => appSheetRoute<T>(
        context,
        const _PageChild(),
        settings: this,
        heightFactor: 2 / 3,
        fullScreen: false,
      ),
      NarrowPanel.screen => screenSheetRoute<T>(context, const _PageChild(), settings: this),
    };
  }
}

/// A form with an address: what `showAppForm` shows, for a page the router
/// keeps.
class FormPage<T> extends Page<T> {
  const FormPage({required this.child, super.key, super.name, super.arguments});
  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.compact
      ? appSheetRoute<T>(context, const _PageChild(), settings: this)
      : appDialogRoute<T>(context, const _PageChild(), settings: this, maxWidth: 580, maxHeight: 780);
}

/// Pictures or videos over the whole window, which come forward from the page
/// they were opened from. That page stays in sight behind one that is
/// [seeThrough].
class ViewerPage<T> extends Page<T> {
  const ViewerPage({required this.child, this.seeThrough = false, super.key, super.name, super.arguments});
  final Widget child;
  final bool seeThrough;

  @override
  Route<T> createRoute(BuildContext context) => PageRouteBuilder<T>(
    settings: this,
    opaque: !seeThrough,
    pageBuilder: (_, _, _) => const _PageChild(),
    transitionDuration: context.motion(200),
    reverseTransitionDuration: context.motion(160),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: seeThrough ? ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: child) : child,
    ),
  );
}

/// What the page of the route shows now: a page can change while it is open.
class _PageChild extends StatelessWidget {
  const _PageChild();

  @override
  Widget build(BuildContext context) => switch (ModalRoute.settingsOf(context)) {
    PanelPage(:final child) || FormPage(:final child) || ViewerPage(:final child) => child,
    final other => throw StateError('No page of these: $other'),
  };
}

/// A [PanelPage] as a page of the platform.
class FullPageRoute<T> extends PageRoute<T> with MaterialRouteTransitionMixin<T> {
  FullPageRoute(PanelPage<T> page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as PanelPage<T>).child;

  @override
  bool get maintainState => true;
}
