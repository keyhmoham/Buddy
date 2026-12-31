import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/deferred_loader.dart';
import '../../design/customization/props/color_props.dart';
import '../../design/theme/place_accent.dart';
import '../../design/widgets/docked_panel.dart';
import '../../design/widgets/panel_page.dart';
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import '../../shared/navigation/deferred_destination.dart';

/// What the address of a page says, and what the one who opened it knows.
class PageAt {
  const PageAt(this._context, {this.path = const {}, this.query = const {}, this.known});

  final BuildContext _context;
  final Map<String, String> path, query;
  final Object? known;

  /// The page shows another part of itself, whose address is [to].
  void move(String to) => AppRoutes.current.move(_context, to, known: known);

  /// Closes the page.
  void close() => unawaited(Navigator.of(_context).maybePop());

  String operator [](String name) => path[name] ?? query[name] ?? '';

  /// The row of the list that opened it.
  Map<String, dynamic> get row => known is Map<String, dynamic> ? known! as Map<String, dynamic> : const {};

  /// What the page is about: an id, or a name where nobody has the id.
  ({String id, String name}) get subject {
    final (:id, :name) = AppPaths.idOrName(this['id']);
    return (id: id, name: name.isEmpty && known is String ? known! as String : name);
  }
}

/// What a page that opens over another is on the window.
enum OverShape {
  /// A panel at the side of a wide window; a page or a sheet on a phone.
  panel,

  /// The whole window, whatever its width.
  window,

  /// A form: in the middle of a wide window, a sheet on a phone.
  form,

  /// Pictures or videos, over the whole window.
  viewer,

  /// The same with the page behind it in sight.
  glass,
}

/// A page that opens over a place of the app.
class OverPage {
  const OverPage(
    this.path,
    this.build, {
    this.width = 560,
    this.narrow = NarrowPanel.page,
    this.edge = DockedEdge.trailing,
    this.shape = OverShape.panel,
    this.closeLabel = _close,
    this.under = const [],
  });

  /// Its address, as the router writes it, with no `/` before it.
  final String path;
  final Widget Function(PageAt at) build;

  /// How wide it is as a panel, and what it is where there is no room for one.
  final double width;
  final NarrowPanel narrow;
  final DockedEdge edge;

  final OverShape shape;

  /// What the space beside the panel says that a tap there does.
  final String Function(AppLocalizations l) closeLabel;
  static String _close(AppLocalizations l) => l.data('Close panel');

  /// The pages that open from it, by the rest of their address. It is under
  /// them, also when a link leads there.
  final List<OverPage> under;

  /// The page as a route, with those [under] it.
  GoRoute route(GlobalKey<NavigatorState> navigator) => GoRoute(
    path: path,
    parentNavigatorKey: navigator,
    pageBuilder: page,
    routes: [for (final next in under) next.route(navigator)],
  );

  /// The page as the address says it.
  Widget child({required Map<String, String> path, required Map<String, String> query, Object? known}) => Builder(
    builder: (context) => build(PageAt(context, path: path, query: query, known: known)),
  );

  Page<Object?> page(BuildContext context, GoRouterState state) {
    final child = this.child(path: state.pathParameters, query: state.uri.queryParameters, known: state.extra);
    final key = state.pageKey, name = state.uri.path;
    return switch (shape) {
      OverShape.panel => PanelPage(
        key: key,
        name: name,
        width: width,
        narrow: narrow,
        edge: edge,
        barrierLabel: closeLabel(context.l10n),
        child: child,
      ),
      OverShape.window => MaterialPage(key: key, name: name, child: child),
      OverShape.form => FormPage(key: key, name: name, child: child),
      OverShape.viewer => ViewerPage(key: key, name: name, child: child),
      OverShape.glass => ViewerPage(key: key, name: name, seeThrough: true, child: child),
    };
  }
}

/// A page with tabs: the first is at [path] itself, and each of the others has
/// its name after it.
List<OverPage> tabbed(
  String path,
  Widget Function(PageAt at) build, {
  double width = 560,
  NarrowPanel narrow = NarrowPanel.page,
  DockedEdge edge = DockedEdge.trailing,
  OverShape shape = OverShape.panel,
  String Function(AppLocalizations l) closeLabel = OverPage._close,
}) => [
  for (final path in [path, '$path/:tab'])
    OverPage(path, build, width: width, narrow: narrow, edge: edge, shape: shape, closeLabel: closeLabel),
];

/// [page] once its library has loaded, in the colour of its part of the app.
Widget later(DeferredLoader loader, Widget Function() page, {PartProp? accent}) {
  final shown = DeferredDestination(loader: loader, builder: (_) => page());
  return accent == null ? shown : PlaceAccent(accent, child: shown);
}
