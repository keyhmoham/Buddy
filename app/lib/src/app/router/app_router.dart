import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand/brand.dart';
import '../../core/l10n/l10n.dart';
import '../../core/platform/browser_history.dart';
import '../../core/platform/platform_mode.dart';
import '../../core/utils/deferred_loader.dart';
import '../../data/providers.dart';
import '../../design/customization/props/color_props.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/place_accent.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../shared/links/marketing_links.dart';
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import '../../shared/navigation/deferred_destination.dart';
import '../app_shell.dart';
import '../platform_home.dart' deferred as platform;
import 'not_found_page.dart';
import 'open_overlays.dart';
import 'over_pages.dart';
import 'page_history.dart';
import 'place_page.dart';
import 'place_routes.dart';

/// The browser whose address bar and buttons the app follows; null where there
/// is none.
final browserHistoryProvider = Provider<BrowserHistory?>((_) => BrowserHistory.here);

/// What the app shows at which address (see `docs/routing.md`).
final routerProvider = Provider<RouterConfig<Object>>((ref) {
  final overlays = ref.watch(openOverlaysProvider);
  final session = ValueNotifier(ref.read(sessionProvider).isLoggedIn);
  ref.listen(sessionProvider.select((s) => s.isLoggedIn), (_, now) => session.value = now);
  final gate = _SignInGate(session);
  final router = GoRouter(
    navigatorKey: appNavigatorKey,
    // The browser's address; elsewhere what the system hands over.
    refreshListenable: session,
    redirect: gate.lead,
    extraCodec: const _KnownCodec(),
    observers: [overlays.window],
    errorPageBuilder: (_, state) => MaterialPage(key: state.pageKey, child: const NotFoundPage()),
    routes: [..._signIn, ..._public, _app(overlays)],
  );
  ref
    ..onDispose(router.dispose)
    ..onDispose(session.dispose);
  final browser = ref.watch(browserHistoryProvider);
  if (browser == null) return router;
  final history = PageHistory(
    router.routeInformationProvider,
    overlays,
    travel: browser.travel,
    restored: browser.kept,
    passing: const {AppPaths.login, AppPaths.signup, AppPaths.ssoComplete},
    sticky: {'platform': ?Uri.base.queryParameters['platform']},
  );
  ref.onDispose(history.dispose);
  return RouterConfig(
    routeInformationProvider: history,
    routeInformationParser: router.routeInformationParser,
    routerDelegate: router.routerDelegate,
    backButtonDispatcher: router.backButtonDispatcher,
  );
});

/// Leads who is not signed in to the sign-in page, and on from there to where
/// they wanted to go.
class _SignInGate {
  _SignInGate(this._signedIn);
  final ValueListenable<bool> _signedIn;

  static const _pages = {AppPaths.login, AppPaths.signup, AppPaths.ssoComplete};
  static const _public = {AppPaths.pricing, AppPaths.howItWorks};

  /// Someone was signed in since the app started. Whoever signs in next need
  /// not be the same person, and starts at the start.
  bool _used = false;

  String? lead(BuildContext context, GoRouterState state) {
    final path = state.uri.path;
    if (_public.contains(path)) return null;
    if (_signedIn.value) {
      _used = true;
      return _pages.contains(path) ? _wanted(state.uri) : _start(context, path);
    }
    if (_pages.contains(path)) return null;
    final from = _used || path == AppPaths.home
        ? null
        : '${Uri(path: path, query: state.uri.hasQuery ? state.uri.query : null)}';
    return '${Uri(path: AppPaths.login, queryParameters: from == null ? null : {'from': from})}';
  }

  /// The first place, by the room there is. In a platform's client it is the
  /// platform's own page.
  static String? _start(BuildContext context, String path) => path != AppPaths.home || PlatformMode.active
      ? null
      : AppWindowClass.of(context).hasNavigationRail
      ? AppPaths.explore
      : AppPaths.chats;

  /// Where the person wanted to go: a page of this app, whatever the address
  /// was made to say.
  static String _wanted(Uri at) {
    final from = Uri.tryParse(at.queryParameters['from'] ?? at.queryParameters['return'] ?? '');
    if (from == null || from.hasScheme || from.hasAuthority || !from.path.startsWith('/')) return AppPaths.home;
    return _pages.contains(from.path) ? AppPaths.home : '$from';
  }
}

/// Signing in and signing up: one page with two sides.
final List<RouteBase> _signIn = [
  for (final path in _SignInGate._pages)
    GoRoute(
      path: path,
      pageBuilder: (context, state) => MaterialPage(
        key: const ValueKey('sign in'),
        name: path,
        child: PlaceAccent(
          ColorProps.auth,
          child: AuthScreen(
            creating: path == AppPaths.signup,
            onCreating: (creating) => Router.neglect(
              context,
              () => GoRouter.of(context).go(
                '${Uri(path: creating ? AppPaths.signup : AppPaths.login, queryParameters: switch (state.uri.queryParameters['from']) {
                  final from? => {'from': from},
                  null => null,
                })}',
              ),
            ),
            back: _SignInGate._wanted(state.uri),
            returned: path == AppPaths.ssoComplete ? state.uri : null,
          ),
        ),
      ),
    ),
];

/// The pages anyone may read.
final List<RouteBase> _public = [
  for (final (String path, String Function(AppLocalizations) title, String Function(AppLocalizations) text) in [
    (AppPaths.pricing, (AppLocalizations l) => l.pricing, (AppLocalizations l) => l.data(pricingBlurb)),
    (
      AppPaths.howItWorks,
      (AppLocalizations l) => l.howItWorks,
      (AppLocalizations l) => Brand.say(l.data(howItWorksBlurb)),
    ),
  ])
    GoRoute(
      path: path,
      builder: (context, _) => MarketingPage(title: title(context.l10n), body: text(context.l10n)),
    ),
];

/// The app of someone who is signed in: its places in their frame, and the
/// pages that open over any of them.
RouteBase _app(OpenOverlays overlays) => ShellRoute(
  observers: [overlays.frame],
  // The window's is told of the window's own routes alone.
  notifyRootObserver: false,
  pageBuilder: (context, state, child) => MaterialPage(
    key: const ValueKey('app'),
    child: AppShell(address: state.uri, child: child),
  ),
  routes: placeRoutes(
    home: PlatformMode.active ? _platformStart : placeHome,
    over: [
      for (final over in overPages())
        GoRoute(path: over.path, parentNavigatorKey: appNavigatorKey, pageBuilder: over.page),
    ],
  ),
);

/// A platform's own page (its published frontend), loaded on first use so that
/// Tooti itself does not carry what it is drawn with.
final _platformHome = DeferredLoader(() => platform.loadLibrary());

/// Loads a platform client's home.
Future<void> loadPlatformHome() async => _platformHome.ensure();

/// A platform's client starts on the platform's page, and not in a part of the
/// app.
Page<void> _platformStart(BuildContext context, GoRouterState state) => PlacePage(
  key: const ValueKey('platform'),
  // Built anew with the router: it leads on when there is no such page.
  // ignore: prefer_const_constructors
  child: DeferredDestination(loader: _platformHome, builder: (_) => platform.PlatformHome()),
);

/// What a page is opened with is for this visit only: an address that is
/// opened again reads its page anew.
class _KnownCodec extends Codec<Object?, Object?> {
  const _KnownCodec();

  @override
  Converter<Object?, Object?> get decoder => const _Nothing();

  @override
  Converter<Object?, Object?> get encoder => const _Nothing();
}

class _Nothing extends Converter<Object?, Object?> {
  const _Nothing();

  @override
  Object? convert(Object? input) => null;
}
