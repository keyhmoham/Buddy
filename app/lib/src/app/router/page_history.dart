import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'open_overlays.dart';

/// Makes the back button of a browser do what the back button of a phone does.
///
/// The router alone gives each address an entry in the browser's history and
/// follows the browser through them. That leaves four things wrong, which
/// this puts right on its way between the router ([_router]) and the browser:
///
///  * back with a sheet, a menu or a dialog open closes that, and not the page
///    under it;
///  * the app's own way back (its arrow, a panel's close button) goes back in
///    the history, where the router alone would add the page before once more,
///    so that the browser's back then opened the page just closed;
///  * an address one only passes through ([passing], such as the sign-in page)
///    leaves no entry, and neither does one that led somewhere else;
///  * [sticky] parts of the first address stay in every address, so that a
///    page opened again is still the same app.
///
/// It keeps the number of an entry, and the address before it, with the entry
/// itself, so that they are known after a reload.
class PageHistory extends RouteInformationProvider with WidgetsBindingObserver {
  PageHistory(
    this._router,
    this._overlays, {
    required void Function(int pages) travel,
    Object? restored,
    this.passing = const {},
    this.sticky = const {},
  }) : _travel = travel {
    if (restored case {_entry: {'at': final num at, 'before': final String before}}) {
      _at = at.toInt();
      if (_at > 0) _addresses[_at - 1] = before;
    }
    _overlays
      ..onOpen = _onOverlay
      ..onPagePopped = () => _popped = true;
    WidgetsBinding.instance.addObserver(this);
  }

  static const _entry = 'tooti.entry';

  final RouteInformationProvider _router;
  final OpenOverlays _overlays;
  final void Function(int pages) _travel;

  /// The paths that are not worth going back to.
  final Set<String> passing;

  /// Parts of the query that every address keeps.
  final Map<String, String> sticky;

  /// The entry the browser shows, and the addresses of those this page knows.
  int _at = 0;
  final Map<int, String> _addresses = {};

  /// What the router said last.
  RouteInformation? _shown;

  /// A page was left by its own way back, and the router has not said yet
  /// which one is shown now.
  bool _popped = false;

  /// The browser went to an entry, and the router has not said yet what is
  /// shown there: another page, where the address leads on to one.
  bool _arrived = false;

  /// The entry the browser is on its way to because the app asked, and what
  /// the router said meanwhile.
  int? _expected;
  (RouteInformation, RouteInformationReportingType)? _waiting;

  /// The first entry has nothing before it to come back from, so a second one
  /// of the same address is put over it when something opens there.
  int? _guard;

  @override
  RouteInformation get value => _router.value;

  @override
  void addListener(VoidCallback listener) => _router.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _router.removeListener(listener);

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _overlays
      ..onOpen = null
      ..onPagePopped = null;
  }

  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    if (_expected != null) {
      _waiting = (routeInformation, type);
      return;
    }
    _shown = routeInformation;
    final address = '${_kept(routeInformation.uri)}';
    final before = _addresses[_at];
    final (popped, arrived) = (_popped, _arrived);
    _popped = _arrived = false;
    if (type == RouteInformationReportingType.neglect ||
        arrived ||
        before == null ||
        before == address ||
        passing.contains(Uri.parse(before).path)) {
      return _write(address, replace: true);
    }
    if (popped) {
      for (var at = _at - 1; _addresses[at] != null; at--) {
        if (_addresses[at] != address) continue;
        _expected = at;
        return _travel(at - _at);
      }
    }
    _write(address, replace: false);
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    final to = switch (routeInformation.state) {
      {_entry: {'at': final num at}} => at.toInt(),
      _ => null,
    };
    // An address typed over the app's own: the router takes it as it comes.
    if (to == null) {
      _at++;
      _addresses
        ..removeWhere((at, _) => at >= _at)
        ..[_at] = '${_kept(routeInformation.uri)}';
      _arrived = true;
      _overlays.removeAll();
      return SynchronousFuture(false);
    }
    final from = _at;
    _at = to;
    if (_expected != null) {
      // The page shown is already the one the browser came back to.
      _expected = null;
      final waiting = _waiting;
      _waiting = null;
      if (waiting != null) {
        routerReportsNewRouteInformation(waiting.$1, type: waiting.$2);
      } else if (_shown case final shown?) {
        _write('${_kept(shown.uri)}', replace: true);
      }
      return SynchronousFuture(true);
    }
    final overGuard = from == _guard && to == from - 1;
    if (overGuard) _guard = null;
    if (to < from && _overlays.any) {
      // The page stays, and so does its entry.
      if (!overGuard) _write(_addresses[from] ?? '${_kept(_shown!.uri)}', replace: false);
      unawaited(
        _overlays.closeTop().then((_) {
          if (_overlays.any) _onOverlay();
        }),
      );
      return SynchronousFuture(true);
    }
    if (overGuard) {
      _travel(-1);
      return SynchronousFuture(true);
    }
    _arrived = true;
    _overlays.removeAll();
    _addresses[to] = '${_kept(routeInformation.uri)}';
    _shown = routeInformation;
    return SynchronousFuture(false);
  }

  void _onOverlay() {
    if (_at != 0 || _expected != null || _shown == null) return;
    _write(_addresses[0]!, replace: false);
    _guard = 1;
  }

  /// Puts what is shown in the browser, over its entry or as a new one.
  void _write(String address, {required bool replace}) {
    if (!replace) {
      _at++;
      _addresses.removeWhere((at, _) => at >= _at);
      if (_guard case final guard? when guard >= _at) _guard = null;
    }
    _addresses[_at] = address;
    final shown = _shown!;
    _router.routerReportsNewRouteInformation(
      RouteInformation(
        uri: Uri.parse(address),
        state: {
          ...?shown.state as Map<Object?, Object?>?,
          _entry: {'at': _at, 'before': _addresses[_at - 1] ?? ''},
        },
      ),
      type: replace ? RouteInformationReportingType.neglect : RouteInformationReportingType.navigate,
    );
  }

  Uri _kept(Uri uri) => sticky.isEmpty ? uri : uri.replace(queryParameters: {...uri.queryParameters, ...sticky});
}
