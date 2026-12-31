import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/l10n.dart';
import '../core/platform/platform_mode.dart';
import '../core/utils/error_text.dart';
import '../data/providers.dart';
import '../design/layout/breakpoints.dart';
import '../design/theme/style_context.dart';
import '../design/tokens/app_icons.dart';
import '../design/widgets/app_menu.dart';
import '../design/widgets/skeleton.dart';
import '../features/desk/presentation/web_page_view.dart';
import '../features/tools/presentation/elpian_app/elpian_app_view.dart';
import '../shared/navigation/app_paths.dart';
import '../shared/navigation/app_routes.dart';

/// Home of a platform's client ([PlatformMode]): the frontend the
/// platform's organization published — an app the agents of a space built —
/// full screen, as the signed-in person of the platform. An Elpian frontend
/// runs natively; a web one in a web view. Its backend uses that space's
/// agents and apps for them. A platform with no frontend yet gets the regular
/// workspace; the menu reaches the workspace and signs out either way.
///
/// Opening it (and bringing the client back to the foreground) wakes the
/// platform's computer first, through the frontend's `_decillion/wake`: it may
/// be asleep, and waking it is for whoever opens the platform, anywhere.
class PlatformHome extends ConsumerStatefulWidget {
  const PlatformHome({super.key});

  @override
  ConsumerState<PlatformHome> createState() => _PlatformHomeState();
}

class _PlatformHomeState extends ConsumerState<PlatformHome> with WidgetsBindingObserver {
  PlatformInfo? get _info => ref.read(platformInfoProvider).value;

  /// Waking the platform's computer: under way, and whether it answered.
  Future<bool>? _waking;
  bool _awake = false;
  DateTime? _awakeAt;
  String _wakeError = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(platformInfoProvider, fireImmediately: true, (_, now) {
      if (now.isLoading || now.value?.frontend == null) return;
      _wakeError = '';
      unawaited(_ensureAwake(force: true));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in front: the computer may have slept meanwhile.
    if (state == AppLifecycleState.resumed && _info?.frontend != null) {
      unawaited(_ensureAwake());
    }
  }

  /// Wakes the platform's computer unless it answered a moment ago ([force]:
  /// the frontend just said it is asleep). One wake at a time.
  Future<bool> _ensureAwake({bool force = false}) {
    final at = _awakeAt;
    if (!force && _awake && at != null && DateTime.now().difference(at) < const Duration(seconds: 60)) {
      return Future.value(true);
    }
    return _waking ??= _wake().whenComplete(() => _waking = null);
  }

  Future<bool> _wake() async {
    final slug = _info?.slug ?? PlatformMode.slug;
    final started = DateTime.now();
    var failures = 0;
    while (mounted) {
      try {
        final w = await ref.read(tootiServiceProvider).platformWake(slug);
        if (w['ready'] == true) {
          if (mounted) {
            setState(() {
              _awake = true;
              _awakeAt = DateTime.now();
              _wakeError = '';
            });
          }
          return true;
        }
        if (w['state'] == 'failed') {
          if (mounted) {
            setState(() => _wakeError = '${w['error'] ?? 'unknown error'}');
          }
          return false;
        }
        failures = 0;
        final ms = (w['retry_after_ms'] as num?)?.toInt() ?? 2000;
        await Future<void>.delayed(Duration(milliseconds: ms.clamp(500, 10000)));
      } catch (e) {
        if (++failures >= 5) {
          if (mounted) setState(() => _wakeError = errorText(e));
          return false;
        }
        await Future<void>.delayed(Duration(seconds: 2 * failures));
      }
      if (DateTime.now().difference(started) > const Duration(minutes: 6)) {
        if (mounted) {
          setState(() => _wakeError = appL10n.data('it is taking too long to wake up'));
        }
        return false;
      }
    }
    return false;
  }

  void _reload() => ref.invalidate(platformInfoProvider);

  void _openWorkspace() => AppRoutes.current.go(context, _workspace);

  /// Where the app itself starts.
  String get _workspace => AppWindowClass.of(context).hasNavigationRail ? AppPaths.explore : AppPaths.chats;

  /// Goes on to the workspace, unless a page is open over this one.
  void _leadOn() {
    if (!mounted || GoRouter.of(context).state.uri.path != AppPaths.home) return;
    Router.neglect(context, _openWorkspace);
  }

  Future<void> _signOut() => ref.read(sessionProvider.notifier).logout();

  Widget _menu() => AppPopupMenuButton<String>(
    key: const ValueKey('platform-menu'),
    tooltip: context.l10n.menu,
    icon: const Icon(AppIcons.more),
    onSelected: (choice) {
      switch (choice) {
        case 'reload':
          _reload();
        case 'workspace':
          _openWorkspace();
        case 'signout':
          _signOut();
      }
    },
    itemBuilder: (_) => [
      menuItem('reload', AppIcons.refreshCw, context.l10n.reload),
      menuItem('workspace', AppIcons.layoutDashboard, context.l10n.workspace),
      menuItem('signout', AppIcons.logOut, context.l10n.signOut),
    ],
  );

  /// While the platform's computer wakes (or when it could not).
  Widget _wakingScreen(PlatformInfo info) {
    final theme = Theme.of(context);
    final failed = _wakeError.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: context.insets(const EdgeInsets.all(24)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (failed)
                  Icon(AppIcons.powerOff, size: context.iconSize(48), color: theme.colorScheme.onSurfaceVariant)
                else
                  const SizedBox.square(dimension: 40, child: CircularProgressIndicator()),
                SizedBox(height: context.space(16)),
                Text(info.name, style: theme.textTheme.titleMedium),
                SizedBox(height: context.space(4)),
                Text(
                  failed ? context.l10n.couldNotWakeUp(_wakeError) : context.l10n.wakingUpThisTakesAMoment,
                  textAlign: TextAlign.center,
                ),
                if (failed) ...[
                  SizedBox(height: context.space(16)),
                  FilledButton.icon(
                    onPressed: () {
                      setState(() => _wakeError = '');
                      _ensureAwake(force: true);
                    },
                    icon: const Icon(AppIcons.refreshCw),
                    label: Text(context.l10n.tryAgain),
                  ),
                  TextButton(onPressed: _signOut, child: Text(context.l10n.signOut)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(platformInfoProvider);
    if (read.isLoading) {
      return const Scaffold(body: SafeArea(child: SkeletonPage()));
    }
    final info = read.value;
    if (read.hasError || info == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: context.insets(const EdgeInsets.all(24)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AppIcons.cloudOff,
                    size: context.iconSize(48),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(height: context.space(12)),
                  Text(context.l10n.thisPlatformCouldNotBeReached, style: Theme.of(context).textTheme.titleMedium),
                  SizedBox(height: context.space(4)),
                  Text(errorText(read.error!), textAlign: TextAlign.center),
                  SizedBox(height: context.space(16)),
                  FilledButton.icon(
                    onPressed: _reload,
                    icon: const Icon(AppIcons.refreshCw),
                    label: Text(context.l10n.tryAgain),
                  ),
                  TextButton(onPressed: _signOut, child: Text(context.l10n.signOut)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final frontend = info.frontend;
    if (frontend == null) {
      // Nothing published yet: the platform's regular workspace.
      WidgetsBinding.instance.addPostFrameCallback((_) => _leadOn());
      return const Scaffold(body: SafeArea(child: SkeletonPage()));
    }
    if (!_awake) return _wakingScreen(info);
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: frontend.isWeb
                  ? WebPageView(
                      key: ValueKey('platform-web-${frontend.url}'),
                      page: frontend.url,
                      embed: 'screen',
                      showStrip: false,
                    )
                  : ElpianAppView(
                      key: ValueKey('platform-elpian-${frontend.url}'),
                      page: frontend.url,
                      entry: frontend.entry,
                      title: frontend.title,
                      onAsleep: () => _ensureAwake(force: true),
                    ),
            ),
            PositionedDirectional(top: 4, end: 4, child: _menu()),
          ],
        ),
      ),
    );
  }
}
