import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/library_presence.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../conversation/presentation/widgets/orbit_strip.dart';
import '../../files/presentation/file_tree.dart';
import '../../tools/presentation/connect/mcp_connect_dialog.dart';
import 'widgets/space_facility_tabs.dart';
import 'widgets/space_memory_tab.dart';
import 'widgets/space_previews_tab.dart';
import 'workspace_library_cards.dart';
import 'workspace_library_files.dart';
import 'workspace_screen.dart';
import 'workspace_wallpaper.dart';

class MobileTabs extends StatelessWidget {
  const MobileTabs({
    required this.selected,
    required this.room,
    required this.onSelect,
  });
  final int selected;
  final String? room;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => SegmentedTabBar(
    selectedIndex: selected,
    onTap: onSelect,
    labels: [context.l10n.desk, room == null ? context.l10n.feed : context.l10n.chat],
    icons: [
      AppIcons.layoutDashboard,
      room == null ? AppIcons.feed : AppIcons.messagesSquare,
    ],
  );
}

class LibraryPanel extends StatelessWidget {
  const LibraryPanel({
    required this.room,
    required this.workspace,
    required this.rooms,
    required this.tab,
    this.bots = const [],
    this.spaceBots = const [],
    this.allBots = const [],
    this.flat = false,
    this.dependencies,
    this.spaceId = '',
    this.roomId = '',
    this.fileRevision = 0,
    required this.onTab,
    this.onOpenApp,
    this.onOpenFile,
    this.openFilePath = '',
    this.onCreateRoom,
    this.onSearch,
    this.onAddBot,
    this.onRemoveBot,
    this.onAddApp,
    this.appConnections = const {},
    this.onConnectApp,
    this.onOpenSettings,
    required this.openRoom,
    this.direct = false,
    this.mediaBuilder,
    this.present,
  });

  /// The gated tabs ([gatedLibraryTabs]) that have something in them; null while that is not known (all are shown).
  final Set<int>? present;
  final String? room;
  final String workspace;
  final List<String> rooms;
  final List<Bot> bots;
  final List<Bot> spaceBots;
  final List<Bot> allBots;
  final int tab;
  final bool flat;
  final AppDependencies? dependencies;
  final String spaceId;
  final String roomId;

  /// Bumped whenever files are uploaded/attached so the file library tabs
  /// (Docs/GIFs/Media/Audio) reload.
  final int fileRevision;
  final ValueChanged<int> onTab;
  final ValueChanged<String> openRoom;
  final ValueChanged<Bot>? onOpenApp;

  /// Opens a workspace file (`/workspace/…`) from the Files tab.
  final ValueChanged<String>? onOpenFile;

  /// The file open now, highlighted in the Files tab.
  final String openFilePath;
  final VoidCallback? onCreateRoom;
  final VoidCallback? onSearch;
  final ValueChanged<Bot>? onAddBot;
  final ValueChanged<Bot>? onRemoveBot;

  /// Adds an MCP app (from the catalog or by its address) to the space.
  final VoidCallback? onAddApp;

  /// Each app's sign-in state here, by bot id: an app each person connects
  /// with their own account offers Connect, or Reconnect once connected.
  final Map<String, ({String auth, bool connected, String name})>
  appConnections;
  final void Function(Bot bot, bool reconnect)? onConnectApp;

  /// Opens the space's settings, from the button under the tabs.
  final VoidCallback? onOpenSettings;

  /// A direct chat: the same rail, without Rooms, Files, Computer, Memory
  /// or Previews. Those belong to a workspace.
  final bool direct;

  /// Fills the Docs / Links / GIFs / Media / Audio tabs (3 to 7) from somewhere other than the space's file library, for a
  /// chat that lives on a messenger network.
  final Widget Function(BuildContext context, int tab)? mediaBuilder;

  /// The first of the space's facility tabs (Files, Computer, Memory,
  /// Previews), which follow the library tabs.
  static const facilitiesTab = 8;
  static const icons = [
    AppIcons.messagesSquare,
    AppIcons.bot,
    AppIcons.puzzle,
    AppIcons.fileText,
    AppIcons.link,
    AppIcons.clapperboard,
    AppIcons.images,
    AppIcons.audioLines,
    AppIcons.folders,
    AppIcons.monitor,
    AppIcons.brain,
    AppIcons.externalLink,
  ];
  static const labels = [
    'Rooms',
    'Agents',
    'Apps',
    'Docs',
    'Links',
    'GIFs',
    'Media',
    'Audio',
    'Files',
    'Computer',
    'Memory',
    'Previews',
  ];

  /// Tabs a direct chat keeps: agents, apps and the media library.
  static const directTabs = <int>[1, 2, 3, 4, 5, 6, 7];

  /// The tabs on the rail: a tab that only lists something (Links, GIFs, Media, Audio, Previews) is there once it has
  /// something to list.
  List<int> get _shown {
    final all = direct ? directTabs : [for (var i = 0; i < icons.length; i++) i];
    final has = present;
    if (has == null) return all;
    return [for (final i in all) if (!gatedLibraryTabs.contains(i) || has.contains(i)) i];
  }

  int get _active {
    final shown = _shown;
    if (shown.contains(tab)) return tab;
    return direct ? shown.first : (shown.contains(0) ? 0 : shown.first);
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    final shown = _shown;
    return WorkspacePanel(
    flat: flat,
    child: Row(
      children: [
        Container(
          width: 58,
          margin: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(8, 10, 6, 10)),
          padding: context.insets(const EdgeInsets.symmetric(vertical: 7)),
          decoration: BoxDecoration(
            color: context.surfaceColor(SurfaceRole.inset),
            borderRadius: ThemeChrome.cardCorners(context),
          ),
          // The library tabs, then (past a divider) the space's
          // facilities; the rail scrolls when the panel is short. The
          // space's settings stay pinned under them.
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final i in shown) ...[
                          // Rooms, the library, then the space's facilities.
                          // A direct chat splits agents and apps from media.
                          if (direct ? i == 3 : (i == 1 || i == facilitiesTab))
                            Container(
                              width: 26,
                              height: 1,
                              margin: context.insets(const EdgeInsets.symmetric(vertical: 5)),
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          Padding(
                            padding: context.insets(const EdgeInsets.symmetric(vertical: 2)),
                            child: Tooltip(
                              message: context.l10n.data(labels[i]),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => onTab(i),
                                  borderRadius: AppShape.borderRadius(context, 16),
                                  child: AnimatedContainer(
                                    duration: context.motion(240),
                                    curve: context.motionCurve,
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: i == active
                                          ? ThemeRoles.selectedFill(context)
                                          : Colors.transparent,
                                      borderRadius: AppShape.borderRadius(context, 16),
                                    ),
                                    child: Icon(
                                      icons[i],
                                      size: context.iconSize(20),
                                      color: i == active
                                          ? ThemeRoles.selectedInk(context)
                                          : Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (onOpenSettings != null) ...[
                Container(
                  width: 26,
                  height: 1,
                  margin: context.insets(const EdgeInsets.symmetric(vertical: 5)),
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                IconButton(
                  tooltip: context.l10n.workspaceSettings,
                  onPressed: onOpenSettings,
                  icon: Icon(
                    AppIcons.settings,
                    size: context.iconSize(20),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(8, 16, 14, 14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.data(labels[active]),
                            style: TextStyle(
                              fontSize: context.text.lead,
                              fontWeight: context.weight(700),
                            ),
                          ),
                          SizedBox(height: context.space(2)),
                          Text(
                            room ?? workspace,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.text.small,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // A facility tab carries its own actions.
                    if (active < facilitiesTab) ...[
                      IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.l10n.find2(context.l10n.data(labels[active]).toLowerCase()),
                        onPressed: onSearch,
                        icon: Icon(AppIcons.search, size: context.iconSize(18)),
                      ),
                      SizedBox(width: context.space(3)),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: active == 0 ? context.l10n.newRoom : context.l10n.add2,
                        onPressed: active == 0 ? onCreateRoom : null,
                        icon: Icon(AppIcons.plus, size: context.iconSize(19)),
                      ),
                    ],
                  ],
                ),
                if (spaceBots.isNotEmpty) ...[
                  SizedBox(height: context.space(8)),
                  OrbitStrip(
                    agents: spaceBots.where((b) => b.isAgent).toList(),
                    tools: spaceBots
                        .where((b) => b.isTool && !b.isSandbox)
                        .toList(),
                    userId: dependencies
                            ?.sessionController.session?.accountId ??
                        '',
                  ),
                ],
                SizedBox(height: context.space(12)),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: context.motion(220),
                    child: KeyedSubtree(
                      key: ValueKey('$workspace-$room-$active'),
                      child: _libraryContent(context, active),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  }

  Widget _libraryContent(BuildContext context, int tab) {
    if (tab == 0) {
      return ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: rooms.length,
        separatorBuilder: (_, __) => SizedBox(height: context.space(7)),
        itemBuilder: (context, index) {
          final name = rooms[index];
          return LibraryRoomCard(
            name: name,
            index: index,
            selected: name == (room ?? hallRoom),
            dependencies: dependencies,
            spaceId: spaceId,
            onTap: () => openRoom(name),
          );
        },
      );
    }
    if (tab >= facilitiesTab) {
      final deps = dependencies;
      if (deps == null || spaceId.isEmpty) {
        return LibraryEmpty(
          icon: AppIcons.cloudOff,
          message: context.l10n.openAWorkspaceToManageIts,
        );
      }
      if (tab == facilitiesTab) {
        return WorkspaceFileTree(
          service: deps.service,
          spaceId: spaceId,
          selected: openFilePath,
          onOpen: (e) => onOpenFile?.call(e.path),
        );
      }
      if (tab == facilitiesTab + 1) {
        return SpaceComputerTab(dependencies: deps, spaceId: spaceId);
      }
      if (tab == facilitiesTab + 2) {
        return SpaceMemoryTab(
          dependencies: deps,
          spaceId: spaceId,
          agents: spaceBots.where((b) => b.isAgent).toList(),
        );
      }
      return SpacePreviewsTab(dependencies: deps, spaceId: spaceId);
    }
    if (tab >= 3 && mediaBuilder != null) return mediaBuilder!(context, tab);
    if (tab >= 3) {
      // Docs / Links / GIFs / Media / Audio are backed by the space's file
      // library (spaces.file_list), filtered by mime type.
      return LibraryFilesList(
        spaceId: spaceId,
        roomId: roomId,
        kind: tab,
        fileRevision: fileRevision,
        dependencies: dependencies,
      );
    }
    if (tab == 1) {
      // Only agents explicitly added to this workspace are shown.
      final agents = spaceBots.where((b) => b.isAgent).toList();
      final candidates = allBots
          .where((b) => b.isAgent && !spaceBots.any((s) => s.id == b.id))
          .toList();
      return ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: agents.length + 1,
        separatorBuilder: (_, __) => SizedBox(height: context.space(7)),
        itemBuilder: (context, index) {
          if (index == agents.length) {
            return AddBotTile(
              label: context.l10n.addAgent,
              icon: AppIcons.bot,
              candidates: candidates,
              userId: dependencies
                      ?.sessionController.session?.accountId ??
                  '',
              onAdd: (b) => onAddBot?.call(b),
            );
          }
          final bot = agents[index];
          return LibraryBotCard(
            bot: bot,
            dependencies: dependencies,
            spaceId: spaceId,
            onRemove: onRemoveBot == null ? null : () => onRemoveBot!(bot),
          );
        },
      );
    }
    if (tab == 2) {
      // Only apps explicitly added to this workspace are shown.
      // The space's own computer is its Files tab, not an app.
      final tools = spaceBots.where((b) => b.isTool && !b.isSandbox).toList();
      final addApp = onAddApp;
      // "Add an app" offers the person's own apps too; the plain picker is
      // only for when it is not available.
      final candidates = addApp != null
          ? const <Bot>[]
          : allBots
                .where(
                  (b) =>
                      b.isTool &&
                      !b.isSandbox &&
                      !spaceBots.any((s) => s.id == b.id),
                )
                .toList();
      if (tools.isEmpty && candidates.isEmpty && addApp == null) {
        return LibraryEmpty(
          icon: AppIcons.miniApps,
          message: context.l10n.noAppsInThisWorkspaceYet,
        );
      }
      return ListView.separated(
        padding: EdgeInsets.zero,
        itemCount:
            tools.length +
            (candidates.isEmpty ? 0 : 1) +
            (addApp == null ? 0 : 1),
        separatorBuilder: (_, __) => SizedBox(height: context.space(7)),
        itemBuilder: (context, index) {
          if (addApp != null && index == tools.length) {
            return AddAppTile(onTap: addApp);
          }
          if (index == tools.length) {
            return AddBotTile(
              label: context.l10n.addApp,
              icon: AppIcons.miniApps,
              candidates: candidates,
              userId: dependencies
                      ?.sessionController.session?.accountId ??
                  '',
              onAdd: (b) => onAddBot?.call(b),
            );
          }
          final bot = tools[index];
          final connection = appConnections[bot.id];
          final connect = onConnectApp;
          return LibraryToolCard(
            bot: bot,
            label: bot.name,
            subtitle:
                personalApp(connection?.auth ?? '') && !connection!.connected
                ? context.l10n.needsYourSignIn
                : '${bot.toolModeLabel} · ${bot.status}',
            icon: AppIcons.miniApps,
            dependencies: dependencies,
            spaceId: spaceId,
            connected: connection?.connected ?? true,
            onConnect: connect == null || !personalApp(connection?.auth ?? '')
                ? null
                : () => connect(bot, connection!.connected),
            onTap: () => onOpenApp?.call(bot),
            onRemove: onRemoveBot == null ? null : () => onRemoveBot!(bot),
          );
        },
      );
    }
    return LibraryEmpty(
      icon: AppIcons.folder,
      message: context.l10n.nothingHereYetUploadFilesTo,
    );
  }
}

/// The workspace library rail for a direct chat: same chrome, without the
/// workspace-only tabs (rooms, files, computer, memory, previews).
class DirectChatLibrary extends StatelessWidget {
  const DirectChatLibrary({
    super.key,
    required this.title,
    required this.tab,
    required this.onTab,
    required this.dependencies,
    required this.spaceId,
    required this.roomId,
    this.agents = const [],
    this.apps = const [],
    this.allBots = const [],
    this.onAddBot,
    this.onRemoveBot,
    this.onAddApp,
    this.onOpenApp,
    this.appConnections = const {},
    this.onConnectApp,
    this.fileRevision = 0,
    this.card = false,
    this.mediaBuilder,
    this.probe,
  });

  /// Reads which of the gated tabs (Links, GIFs, Media, Audio) have content, when the drawer opens. Without it all show.
  final Future<Set<int>> Function()? probe;

  /// See [LibraryPanel.mediaBuilder].
  final Widget Function(BuildContext context, int tab)? mediaBuilder;
  final String title;
  final int tab;
  final ValueChanged<int> onTab;
  final AppDependencies dependencies;
  final String spaceId;
  final String roomId;
  final List<Bot> agents;
  final List<Bot> apps;
  final List<Bot> allBots;
  final ValueChanged<Bot>? onAddBot;
  final ValueChanged<Bot>? onRemoveBot;
  final VoidCallback? onAddApp;
  final ValueChanged<Bot>? onOpenApp;
  final Map<String, ({String auth, bool connected, String name})>
  appConnections;
  final void Function(Bot bot, bool reconnect)? onConnectApp;
  final int fileRevision;

  /// Glass card, for the desktop flyout. The drawer stays flat.
  final bool card;

  @override
  Widget build(BuildContext context) {
    return ThemeSlotHost(
      slot: FeatureSlots.workspaceRail,
      child: ThemeSlotHost(
        slot: ThemeChromeSlots.workspaceRail,
        child: _withPresence(
          (present) => LibraryPanel(
          present: present,
          direct: true,
          mediaBuilder: mediaBuilder,
          room: title,
          workspace: title,
          rooms: const [],
          spaceBots: [...agents, ...apps],
          allBots: allBots,
          tab: tab,
          flat: !card,
          dependencies: dependencies,
          spaceId: spaceId,
          roomId: roomId,
          fileRevision: fileRevision,
          onTab: onTab,
          onAddBot: onAddBot,
          onRemoveBot: onRemoveBot,
          onAddApp: onAddApp,
          onOpenApp: onOpenApp,
          appConnections: appConnections,
          onConnectApp: onConnectApp,
          openRoom: (_) {},
        ),
        ),
      ),
    );
  }

  Widget _withPresence(Widget Function(Set<int>? present) build) {
    final read = probe;
    if (read == null || spaceId.isEmpty) return build(null);
    return LibraryPresence(
      probeKey: '$spaceId/$roomId/${mediaBuilder != null}',
      probe: read,
      builder: (context, present) => build(present),
    );
  }
}
