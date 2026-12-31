import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The sheets, menus, dialogs and other routes without an address that are
/// open now, over any page.
final openOverlaysProvider = Provider<OpenOverlays>((ref) => OpenOverlays());

class OpenOverlays {
  final List<Route<dynamic>> _open = [];

  /// The window's own navigator, and the one inside the app's frame.
  late final _Observer _window = _Observer(this);
  late final _Observer _frame = _Observer(this);

  /// What tells of the routes of the window, and of those in the frame of the
  /// app.
  NavigatorObserver get window => _window;
  NavigatorObserver get frame => _frame;

  /// Called when one opens.
  VoidCallback? onOpen;

  /// Called when a page with an address was left by its own way back.
  VoidCallback? onPagePopped;

  /// Whether something is open that back closes before it leaves the page: in
  /// front of it, or a part of its own, such as the drawer of a room list. A
  /// page that was opened from a sheet is over that sheet, and closes first.
  bool get any {
    final front = _front;
    return front != null && (front.settings is! Page || front.willHandlePopInternally);
  }

  /// The route in front: over the frame of the app, or in it.
  Route<dynamic>? get _front =>
      (_window._routes.length > 1 ? null : _frame._routes.lastOrNull) ?? _window._routes.lastOrNull;

  /// Asks what is in front to close, as the back button of a phone does: it
  /// may ask first, or stay.
  Future<void> closeTop() async => await _front?.navigator?.maybePop();

  /// Takes all of them away at once: the place under them is left.
  void removeAll() {
    for (final route in _open.reversed.toList()) {
      route.navigator?.removeRoute(route);
    }
  }
}

class _Observer extends NavigatorObserver {
  _Observer(this._overlays);
  final OpenOverlays _overlays;

  /// Every route of the navigator, the one in front last.
  final List<Route<dynamic>> _routes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.insert(_routes.lastIndexWhere((r) => r == previousRoute) + 1, route);
    _add(route);
  }

  void _add(Route<dynamic> route) {
    if (route.settings is Page) return;
    _overlays._open.add(route);
    _overlays.onOpen?.call();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    if (!_overlays._open.remove(route) && route.settings is Page) _overlays.onPagePopped?.call();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _overlays._open.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = _routes.indexWhere((r) => r == oldRoute);
    if (oldRoute != null) didRemove(oldRoute, null);
    if (newRoute == null) return;
    _routes.insert(at < 0 ? _routes.length : at, newRoute);
    _add(newRoute);
  }
}
