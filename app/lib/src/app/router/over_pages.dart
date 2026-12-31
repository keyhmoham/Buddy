// A page of a library that loads when it is first opened has no const
// constructor.
// ignore_for_file: prefer_const_constructors
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/deferred_loader.dart';
import '../../design/customization/props/color_props.dart';
import '../../design/theme/place_accent.dart';
import '../../design/widgets/docked_panel.dart';
import '../../design/widgets/panel_page.dart';
import '../../domain/models/post.dart';
import '../../features/account/domain/account_area.dart';
import '../../features/account/presentation/account_panel.dart';
import '../../features/admin/presentation/admin_entry.dart' deferred as admin;
import '../../features/agents/presentation/my_agents_page.dart' deferred as my_agents;
import '../../features/assistant/presentation/tasks_panel.dart';
import '../../features/chats/presentation/requests_panel.dart';
import '../../features/desk/presentation/widgets_library.dart';
import '../../features/developer/presentation/developer_console.dart' deferred as developer;
import '../../features/explore/presentation/channels_page.dart';
import '../../features/feed/presentation/following_page.dart';
import '../../features/messengers/presentation/found/network_search.dart';
import '../../features/music/presentation/music_library_page.dart';
import '../../features/settings/presentation/settings_entry.dart';
import '../../features/settings/presentation/settings_pane.dart';
import '../../features/settings/presentation/widgets/devices_panel.dart' deferred as devices;
import '../../features/store/presentation/market_screen.dart' deferred as market;
import '../../features/themes/presentation/studio/theme_studio_screen.dart' deferred as studio;
import '../../features/themes/presentation/themes_store_screen.dart' deferred as themes;
import '../../features/workspace/presentation/workspace_entry.dart' as workspace;
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import '../../shared/navigation/deferred_destination.dart';
import '../../shared/theme_slots/theme_slot_host.dart';
import '../../shared/widgets/notifications_menu.dart';
import 'not_found_page.dart';

/// What the address of a page says, and what the one who opened it knows.
class PageAt {
  const PageAt(this._context, {this.path = const {}, this.query = const {}, this.known});

  final BuildContext _context;
  final Map<String, String> path, query;
  final Object? known;

  /// The page shows another part of itself, whose address is [to].
  void move(String to) => AppRoutes.current.move(_context, to, known: known);

  String operator [](String name) => path[name] ?? query[name] ?? '';

  /// The row of the list that opened it.
  Map<String, dynamic> get row => known is Map<String, dynamic> ? known! as Map<String, dynamic> : const {};

  /// What the page is about: an id, or a name where nobody has the id.
  ({String id, String name}) get subject {
    final (:id, :name) = AppPaths.idOrName(this['id']);
    return (id: id, name: name.isEmpty && known is String ? known! as String : name);
  }
}

/// A page that opens over a place of the app.
class OverPage {
  const OverPage(
    this.path,
    this.build, {
    this.width = 560,
    this.narrow = NarrowPanel.page,
    this.edge = DockedEdge.trailing,
    this.fills = false,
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

  /// It takes the whole window at any width.
  final bool fills;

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
    return fills
        ? MaterialPage(key: state.pageKey, name: state.uri.path, child: child)
        : PanelPage(
            key: state.pageKey,
            name: state.uri.path,
            width: width,
            narrow: narrow,
            edge: edge,
            barrierLabel: closeLabel(context.l10n),
            child: child,
          );
  }
}

/// A library whose page loads when it is first opened.
final _admin = DeferredLoader(() => admin.loadLibrary());
final _developer = DeferredLoader(() => developer.loadLibrary());
final _devices = DeferredLoader(() => devices.loadLibrary());
final _market = DeferredLoader(() => market.loadLibrary());
final _myAgents = DeferredLoader(() => my_agents.loadLibrary());
final _studio = DeferredLoader(() => studio.loadLibrary());
final _themes = DeferredLoader(() => themes.loadLibrary());

/// Loads every page that loads on first use.
Future<void> loadOverPages() async {
  for (final loader in [_admin, _developer, _devices, _market, _myAgents, _studio, _themes]) {
    await loader.ensure();
  }
}

Widget _later(DeferredLoader loader, Widget Function() page, {PartProp? accent}) {
  final shown = DeferredDestination(loader: loader, builder: (_) => page());
  return accent == null ? shown : PlaceAccent(accent, child: shown);
}

Widget _profile(String section, PageAt at) =>
    workspace.profilePage(section: section, id: at.subject.id, title: at.subject.name, spaceId: at['space']);

String _closeProfile(AppLocalizations l) => l.closeProfile;

/// A page with tabs: the first is at [path] itself, and each of the others has
/// its name after it.
List<OverPage> _tabbed(
  String path,
  Widget Function(PageAt at) build, {
  double width = 560,
  NarrowPanel narrow = NarrowPanel.page,
  DockedEdge edge = DockedEdge.trailing,
  bool fills = false,
  String Function(AppLocalizations l) closeLabel = OverPage._close,
}) => [
  for (final path in [path, '$path/:tab'])
    OverPage(path, build, width: width, narrow: narrow, edge: edge, fills: fills, closeLabel: closeLabel),
];

/// Every page that opens over a place of the app: the profiles, and the pages
/// the You page, Explore and a chat lead to.
List<OverPage> overPages() => [
  for (final (path, section) in const [
    ('people', 'Users'),
    ('agents', 'Agents'),
    ('apps', 'Apps'),
    ('spaces', 'Spaces'),
    ('rooms', 'Rooms'),
  ])
    OverPage('$path/:id', (at) => _profile(section, at), closeLabel: _closeProfile),
  OverPage(
    'posts/:id',
    (at) => workspace.postPage(at['id'], known: at.known is SocialPost ? at.known! as SocialPost : null),
    width: 640,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closePost,
  ),
  ..._tabbed(
    'store',
    (at) => _later(
      _market,
      () => market.MarketScreen(tab: at['tab'], onTab: (tab) => at.move(AppPaths.store(tab))),
      accent: ColorProps.market,
    ),
  ),
  OverPage('themes', (_) => _later(_themes, () => themes.ThemesStoreScreen(), accent: ColorProps.market)),
  ..._tabbed(
    'themes/studio',
    (at) => _later(
      _studio,
      () => studio.ThemeStudioScreen(tab: at['tab'], onTab: (tab) => at.move(AppPaths.themeStudio(tab))),
    ),
    width: 1240,
    narrow: NarrowPanel.sheet,
  ),
  ..._tabbed(
    'my-agents',
    (at) => _later(
      _myAgents,
      () => my_agents.MyAgentsPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.myAgents(tab))),
      accent: ColorProps.market,
    ),
  ),
  OverPage('music', (_) => const MusicLibraryPage()),
  ..._tabbed(
    'following',
    (at) => PlaceAccent(
      ColorProps.feed,
      child: FollowingPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.following(tab))),
    ),
  ),
  OverPage('channels', (at) => ChannelsPage(choices: at.known is NetworkSearch ? at.known! as NetworkSearch : null)),
  ..._tabbed(
    'tasks',
    (at) => TasksPanel(tab: at['tab'], onTab: (tab) => at.move(AppPaths.tasks(tab))),
    closeLabel: (l) => l.closeTasks,
  ),
  OverPage('requests', (_) => const RequestsPanel(), width: 720, narrow: NarrowPanel.sheet),
  ..._tabbed(
    'widgets',
    (at) => WidgetsLibrary(space: at['tab'], onSpace: (space) => at.move(AppPaths.widgets(space))),
    width: 980,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closeWidgetsLibrary,
  ),
  OverPage('messengers', (_) => settingsPage(SettingsPane.messengers), closeLabel: (l) => l.data('Close messengers')),
  ..._tabbed(
    'notifications',
    (at) => NotificationsPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.notifications(tab))),
    width: 400,
    edge: DockedEdge.leading,
    narrow: NarrowPanel.lowSheet,
    closeLabel: (l) => l.closeNotifications,
  ),
  OverPage('devices', (_) => _later(_devices, () => devices.DevicesPanel()), narrow: NarrowPanel.sheet),
  for (final path in const ['search', 'search/:tab', 'search/:scope/:tab'])
    OverPage(
      path,
      (at) => workspace.searchPage(
        query: at['q'],
        spaceId: at['space'],
        name: at.known is String ? at.known! as String : '',
        tab: [if (at['scope'].isNotEmpty) at['scope'], at['tab']].join('/'),
        onAsked: (query, tab) => at.move(AppPaths.find(query: query, space: at['space'], tab: tab)),
      ),
      width: 920,
      narrow: NarrowPanel.sheet,
      closeLabel: (l) => l.closeExplore,
    ),
  for (final area in AccountArea.values)
    OverPage(
      'account/${area.name}',
      (_) => AccountPanel(area: area),
      width: area == AccountArea.invitations ? 760 : 1000,
      narrow: NarrowPanel.sheet,
    ),
  OverPage('pages/:id', (at) => ThemeIslandPage(id: at['id'])),
  for (final path in const ['developer', 'developer/:page'])
    OverPage(
      path,
      (at) => _later(
        _developer,
        () => developer.DeveloperConsole(page: at['page'], onPage: (page) => at.move(AppPaths.developer(page))),
      ),
      fills: true,
    ),
  for (final path in const ['admin', 'admin/:page'])
    OverPage(
      path,
      (at) => _adminPage(() => admin.AdminScreen(page: at['page'], onPage: (page) => at.move(AppPaths.admin(page)))),
      fills: true,
      under: path == 'admin' ? const [] : _adminDetails,
    ),
];

/// All of them with their whole address, those under another page too.
Iterable<(String, OverPage)> everyOverPage() sync* {
  for (final page in overPages()) {
    yield (page.path, page);
    for (final next in page.under) {
      yield ('${page.path}/${next.path}', next);
    }
  }
}

/// One person or one project of the node, from its list in the administration,
/// and the parts of its page.
final _adminDetails = [
  for (final path in const [':id', ':id/:tab'])
    OverPage(
      path,
      (at) => switch (at['page']) {
        'users' => _adminPage(
          () => admin.UserPage(
            id: at['id'],
            known: at.row,
            tab: at['tab'],
            onTab: (tab) => at.move(AppPaths.adminUser(at['id'], tab: tab)),
          ),
        ),
        'projects' => _adminPage(
          () => admin.ProjectPage(
            id: at['id'],
            known: at.row,
            tab: at['tab'],
            onTab: (tab) => at.move(AppPaths.adminProject(at['id'], tab: tab)),
          ),
        ),
        _ => const NotFoundPage(),
      },
      fills: true,
    ),
];

Widget _adminPage(Widget Function() page) => AdminOnly(child: _later(_admin, page, accent: ColorProps.admin));
