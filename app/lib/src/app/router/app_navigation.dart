import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/my_places.dart';
import '../../domain/models/chat_summary.dart';
import '../../domain/models/uploaded_file.dart';
import '../../features/conversation/presentation/widgets/shared_file_viewer.dart' as files;
import '../../features/settings/presentation/profile_menu.dart' as profile;
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import 'app_place.dart';
import 'open_overlays.dart';

/// Sets the app up to go by addresses: in the browser they are plain paths,
/// and every page has its own there, also one that opened over another.
void installAppNavigation() {
  usePathUrlStrategy();
  GoRouter.optionURLReflectsImperativeAPIs = true;
  AppRoutes.current = const AppNavigation();
}

/// Opens every page through the router.
class AppNavigation extends AppRoutes {
  const AppNavigation();

  /// The router of the app; null where a page is shown without it.
  static GoRouter? routerOf(BuildContext context) =>
      GoRouter.maybeOf(context) ??
      switch (appNavigatorKey.currentContext) {
        final app? => GoRouter.maybeOf(app),
        null => null,
      };

  GoRouter _router(BuildContext context) => routerOf(context) ?? (throw StateError('No router above this page'));

  /// Whatever is open over the pages closes: it belongs to the one that is
  /// left.
  void _clear(BuildContext context) =>
      ProviderScope.containerOf(context, listen: false).read(openOverlaysProvider).removeAll();

  @override
  Future<Object?> open(BuildContext context, String path, {Object? known}) async {
    final router = _router(context);
    // A second tap on what opened it.
    if ('${router.state.uri}' == path) return null;
    if (_isPlace(router, path)) return _openPlace(context, router, path, known);
    return router.push<Object>(path, extra: known);
  }

  /// Whether the page at [path] is one of a place, and does not open over it.
  static bool _isPlace(GoRouter router, String path) {
    final route = router.configuration.findMatch(Uri.parse(path)).matches.lastOrNull?.route;
    return !(route is GoRoute && route.parentNavigatorKey == appNavigatorKey);
  }

  @override
  void go(BuildContext context, String path, {Object? known}) {
    final router = _router(context);
    _clear(context);
    router.go(path, extra: known);
  }

  /// Gives the page that is shown another address by [change]. The browser
  /// hears of it at once, and not with the next frame as the router tells it:
  /// a page opened meanwhile would else take the place of this one in the
  /// history.
  void _inPlace(GoRouter router, void Function() change) {
    change();
    final shown = router.routeInformationParser.restoreRouteInformation(router.routerDelegate.currentConfiguration);
    if (shown == null) return;
    Router.of(
      appNavigatorKey.currentContext!,
    ).routeInformationProvider?.routerReportsNewRouteInformation(shown, type: RouteInformationReportingType.neglect);
  }

  @override
  void move(BuildContext context, String path, {Object? known}) {
    final router = _router(context);
    _inPlace(router, () => unawaited(router.replace<void>(path, extra: known)));
  }

  @override
  void correct(BuildContext context, String path, {Object? known}) {
    final router = _router(context);
    // A page a phone put over the tab the person was on stays over it.
    if (router.routerDelegate.currentConfiguration.last is ImperativeRouteMatch) {
      return move(context, path, known: known);
    }
    _inPlace(router, () => router.go(path, extra: known));
  }

  /// Opens a page of a place. A phone puts it over the tab the person is on,
  /// so that they come back there; else it is shown in its own place.
  Future<Object?> _openPlace(BuildContext context, GoRouter router, String path, Object? known) async {
    final window = appNavigatorKey.currentContext!;
    final here = router.state.uri;
    final phone = PlaceLayout.of(window, AppSection.chats) == PlaceLayout.phone;
    _clear(context);
    if (phone && AppPlace.of(here, phone: true).isRoot) return router.push<Object>(path, extra: known);
    router.go(path, extra: known);
    return null;
  }

  /// The place of a wide window, whatever page is open over it.
  AppPlace _placeUnder(GoRouter router) => AppPlace.of(router.routerDelegate.currentConfiguration.uri, phone: false);

  @override
  void openChat(BuildContext context, ChatSummary chat) {
    final router = _router(context), window = appNavigatorKey.currentContext!;
    final path = AppPaths.chat(chat), here = _placeUnder(router);
    final beside =
        (chat.direct || chat.isBridged) &&
        here.section == AppSection.explore &&
        PlaceLayout.of(window, AppSection.explore) != PlaceLayout.phone;
    if (!beside) {
      unawaited(_openPlace(context, router, path, chat.direct || chat.isBridged ? chat : chat.spaceName));
      return;
    }
    final (:query, :tab, :only) = here.ask!;
    go(
      context,
      AppPaths.besideExplore(path, query: query, tab: tab, only: only),
      known: chat,
    );
  }

  @override
  Future<void> openSpace(BuildContext context, {String id = '', String name = ''}) async {
    final router = _router(context);
    var space = id;
    if (space.isEmpty) {
      final spaces = await ProviderScope.containerOf(context, listen: false).read(mySpacesProvider.future);
      space = spaces.where((s) => s.name == name).firstOrNull?.id ?? '';
      if (space.isEmpty || !context.mounted) return;
    }
    await _openPlace(context, router, AppPaths.space(space), name);
  }

  @override
  Future<void> openProfileMenu(BuildContext context, {BuildContext? anchor}) =>
      profile.showProfileMenu(context, anchor: anchor);

  @override
  Future<void> openSharedFile(
    BuildContext context, {
    required UploadedFile file,
    required String url,
    required Map<String, String> headers,
    Future<Uint8List> Function(UploadedFile file)? download,
  }) => files.openSharedFile(context, file: file, url: url, headers: headers, download: download);
}
