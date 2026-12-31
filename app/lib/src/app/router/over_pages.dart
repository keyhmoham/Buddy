// A page of a library that loads when it is first opened has no const
// constructor.
// ignore_for_file: prefer_const_constructors
import 'package:flutter/material.dart';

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
import '../../features/assistant/presentation/setup_panel.dart';
import '../../features/assistant/presentation/shared_folders_panel.dart';
import '../../features/assistant/presentation/tasks_panel.dart';
import '../../features/chats/presentation/new_chat_page.dart';
import '../../features/chats/presentation/requests_panel.dart';
import '../../features/desk/presentation/widgets_library.dart';
import '../../features/developer/presentation/developer_console.dart' deferred as developer;
import '../../features/explore/presentation/channels_page.dart';
import '../../features/feed/presentation/following_page.dart';
import '../../features/messengers/presentation/connect_page.dart';
import '../../features/messengers/presentation/found/network_search.dart';
import '../../features/music/presentation/music_library_page.dart';
import '../../features/settings/presentation/settings_entry.dart';
import '../../features/settings/presentation/settings_pane.dart';
import '../../features/settings/presentation/widgets/devices_panel.dart' deferred as devices;
import '../../features/store/presentation/market_screen.dart' deferred as market;
import '../../features/themes/presentation/studio/theme_studio_screen.dart' deferred as studio;
import '../../features/themes/presentation/themes_store_screen.dart' deferred as themes;
import '../../features/tools/presentation/bot_page.dart';
import '../../features/workspace/presentation/workspace_entry.dart' as workspace;
import '../../shared/music/music_player_page.dart';
import '../../shared/music/music_queue_sheet.dart';
import '../../shared/navigation/app_paths.dart';
import '../../shared/theme_slots/theme_slot_host.dart';
import '../../shared/widgets/notifications_menu.dart';
import 'messenger_pages.dart';
import 'network_pages.dart';
import 'not_found_page.dart';
import 'over_page.dart';
import 'space_pages.dart';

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

Widget _profile(String section, PageAt at) =>
    workspace.profilePage(section: section, id: at.subject.id, title: at.subject.name, spaceId: at['space']);

String _closeProfile(AppLocalizations l) => l.closeProfile;

/// Every page that opens over a place of the app: the profiles, and the pages
/// the You page, Explore and a chat lead to.
List<OverPage> overPages() => [
  ...spacePages(),
  ...networkPages(),
  for (final (path, section) in const [
    ('people', 'Users'),
    ('agents', 'Agents'),
    ('apps', 'Apps'),
    ('spaces', 'Spaces'),
    ('rooms', 'Rooms'),
  ])
    OverPage('$path/:id', (at) => _profile(section, at), closeLabel: _closeProfile),
  for (final following in const [true, false])
    OverPage(
      'people/:id/${following ? 'following' : 'followers'}',
      (at) => workspace.followsPage(at['id'], following: following),
      closeLabel: _closeProfile,
    ),
  OverPage(
    'posts/:id',
    (at) => workspace.postPage(at['id'], known: at.known is SocialPost ? at.known! as SocialPost : null),
    width: 640,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closePost,
  ),
  ...tabbed(
    'store',
    (at) => later(
      _market,
      () => market.MarketScreen(tab: at['tab'], onTab: (tab) => at.move(AppPaths.store(tab))),
      accent: ColorProps.market,
    ),
  ),
  OverPage('themes', (_) => later(_themes, () => themes.ThemesStoreScreen(), accent: ColorProps.market)),
  ...tabbed(
    'themes/studio',
    (at) => later(
      _studio,
      () => studio.ThemeStudioScreen(tab: at['tab'], onTab: (tab) => at.move(AppPaths.themeStudio(tab))),
    ),
    width: 1240,
    narrow: NarrowPanel.sheet,
  ),
  ...tabbed(
    'my-agents',
    (at) => later(
      _myAgents,
      () => my_agents.MyAgentsPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.myAgents(tab))),
      accent: ColorProps.market,
    ),
  ),
  OverPage(
    'my-agents/:id/chat',
    (at) => later(
      _myAgents,
      () => BotPage(
        id: at['id'],
        known: at.known,
        builder: (bot) => my_agents.AgentChatSheet(bot: bot),
      ),
      accent: ColorProps.market,
    ),
    narrow: NarrowPanel.sheet,
  ),
  OverPage('music', (_) => const MusicLibraryPage()),
  OverPage('music/player', (_) => const MusicPlayerPage(), shape: OverShape.window),
  OverPage('music/queue', (_) => const MusicQueue(), narrow: NarrowPanel.sheet),
  ...tabbed(
    'following',
    (at) => PlaceAccent(
      ColorProps.feed,
      child: FollowingPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.following(tab))),
    ),
  ),
  OverPage('channels', (at) => ChannelsPage(choices: at.known is NetworkSearch ? at.known! as NetworkSearch : null)),
  ...tabbed(
    'tasks',
    (at) => TasksPanel(tab: at['tab'], onTab: (tab) => at.move(AppPaths.tasks(tab))),
    closeLabel: (l) => l.closeTasks,
  ),
  OverPage('requests', (_) => const RequestsPanel(), width: 720, narrow: NarrowPanel.sheet),
  ...tabbed(
    'widgets',
    (at) => WidgetsLibrary(space: at['tab'], onSpace: (space) => at.move(AppPaths.widgets(space))),
    width: 980,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closeWidgetsLibrary,
  ),
  OverPage(
    'messengers',
    (_) => settingsPage(SettingsPane.messengers),
    closeLabel: (l) => l.data('Close messengers'),
    under: [
      OverPage(
        'connect/:network',
        (at) => ConnectPage(id: at['network'], local: at['on'] == 'device', known: at.known),
        shape: OverShape.form,
      ),
    ],
  ),
  ...tabbed(
    'notifications',
    (at) => NotificationsPage(tab: at['tab'], onTab: (tab) => at.move(AppPaths.notifications(tab))),
    width: 400,
    edge: DockedEdge.leading,
    narrow: NarrowPanel.lowSheet,
    closeLabel: (l) => l.closeNotifications,
  ),
  OverPage('setup', (_) => const SetupPanel(), narrow: NarrowPanel.sheet),
  OverPage('shared-folders', (_) => const SharedFoldersPanel(), narrow: NarrowPanel.sheet),
  OverPage('devices', (_) => later(_devices, () => devices.DevicesPanel()), narrow: NarrowPanel.sheet),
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
      (at) => later(
        _developer,
        () => developer.DeveloperConsole(page: at['page'], onPage: (page) => at.move(AppPaths.developer(page))),
      ),
      shape: OverShape.window,
    ),
  for (final path in const ['admin', 'admin/:page'])
    OverPage(
      path,
      (at) => _adminPage(() => admin.AdminScreen(page: at['page'], onPage: (page) => at.move(AppPaths.admin(page)))),
      shape: OverShape.window,
      under: path == 'admin' ? const [] : _adminDetails,
    ),
];

/// The pages that open over the list of chats, which is under them also when a
/// link leads there. Their address goes on from the list's.
List<OverPage> chatListPages() => [OverPage('new', (_) => const NewChatSheet(), narrow: NarrowPanel.sheet)];

/// All of them with their whole address.
Iterable<(String, OverPage)> everyOverPage() => [
  ..._withAddress('', overPages()),
  ..._withAddress('chats/', chatListPages()),
  ..._withAddress('chats/:network/:chat/', messengerChatPages()),
];

Iterable<(String, OverPage)> _withAddress(String before, List<OverPage> pages) sync* {
  for (final page in pages) {
    yield ('$before${page.path}', page);
    yield* _withAddress('$before${page.path}/', page.under);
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
        'developer-api' when at['tab'].isEmpty => _adminPage(() => admin.DeveloperOrgPage(id: at['id'], known: at.row)),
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
      shape: OverShape.window,
    ),
];

Widget _adminPage(Widget Function() page) => AdminOnly(child: later(_admin, page, accent: ColorProps.admin));
