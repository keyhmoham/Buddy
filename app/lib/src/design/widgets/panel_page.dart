import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import 'adaptive_sheet.dart';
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

/// What the page of the route shows now: a page can change while it is open.
class _PageChild extends StatelessWidget {
  const _PageChild();

  @override
  Widget build(BuildContext context) => (ModalRoute.settingsOf(context)! as PanelPage<dynamic>).child;
}

/// A [PanelPage] as a page of the platform.
class FullPageRoute<T> extends PageRoute<T> with MaterialRouteTransitionMixin<T> {
  FullPageRoute(PanelPage<T> page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as PanelPage<T>).child;

  @override
  bool get maintainState => true;
}
