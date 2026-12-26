import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/l10n.dart';
import '../design/customization/feature_slots.dart';
import '../design/customization/props/color_props.dart';
import '../design/customization/props/layout_props.dart';
import '../design/customization/props/shape_props.dart';
import '../design/layout/app_layout.dart';
import '../design/layout/breakpoints.dart';
import '../design/theme/place_accent.dart';
import '../design/theme/shapes.dart';
import '../design/theme/style_context.dart';
import '../design/tokens/app_icons.dart';
import '../design/tokens/design_palette.dart';
import '../design/tokens/theme_surface.dart';
import '../design/widgets/page_parts.dart';
import '../features/assistant/presentation/assistant.dart';
import '../features/chats/presentation/chat_page.dart';
import '../features/chats/presentation/chats_page.dart';
import '../features/desk/presentation/widgets_library.dart';
import '../features/feed/presentation/search_feed_screen.dart';
import '../features/gadgets/presentation/gadgets_controller.dart';
import '../features/settings/presentation/profile_menu.dart';
import '../features/workspace/presentation/workspace_entry.dart' as workspace_entry;
import '../shared/app_dependencies.dart';
import '../shared/pet/decillion_look.dart';
import '../shared/rich_text/rich_post_content.dart';
import '../shared/theme_slots/theme_slot_host.dart';
import '../shared/widgets/notifications_menu.dart';

enum _ShellDestination { chats, explore, you }

/// Root shell.
///
/// Compact windows keep the existing phone shell (bottom pill navigation).
/// Tablets and wider windows get a navigation rail (the assistant, then icons
/// with their labels underneath) and render every
/// destination inside the content pane, so navigation, back behaviour and
/// window-size class stay consistent on desktop.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.dependencies});
  final AppDependencies dependencies;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _workspace = 'Home';
  String? _initialSpaceId;

  /// Room to select when the workspace page opens, from the home chats list.
  String? _initialRoom;
  String? _initialRoomId;

  /// Phone home tab. The assistant on first land; Chats when leaving a
  /// workspace (a workspace is opened from the chats list).
  HomeMobileTab _mobileTab = HomeMobileTab.chats;

  /// Bumps whenever the workspace is opened from outside (feed, chats,
  /// spaces). Decides when the docked workspace gets a fresh state; internal
  /// switches keep the same screen mounted.
  int _workspaceEpoch = 0;

  /// Desktop destination and whether a space is open inside the shell.
  _ShellDestination _destination = _ShellDestination.explore;
  bool _inWorkspace = false;

  /// Rings the page that is showing, so it opens the assistant in its own
  /// place.
  final _assistantAsks = _Bell();

  @override
  void dispose() {
    _assistantAsks.dispose();
    super.dispose();
  }

  Future<void> _openAssistant() async {
    if (!_inWorkspace && _destination != _ShellDestination.you) {
      _assistantAsks.ring();
      return;
    }
    final chat = await openAssistantChat(context, widget.dependencies);
    if (mounted && chat != null) {
      await showChat(context, widget.dependencies, chat);
    }
  }

  @override
  void initState() {
    super.initState();
    // A post's author (or a shared post's original author) opens their
    // profile wherever the post shows.
    PostLinks.openAccount = (context, accountId, handle) {
      unawaited(
        workspace_entry.showAccountProfile(
          context,
          widget.dependencies,
          accountId: accountId,
          handle: handle,
        ),
      );
    };
    // On a desktop where the person let agents use this computer, keep
    // answering them.
    hostAgentFor(widget.dependencies).restore().ignore();
    unawaited(_firstDay());
  }

  /// On a person's first day the lead greets them in their home chat and
  /// asks what they work on; the setup checklist then shows what is left.
  Future<void> _firstDay() async {
    try {
      final out = await widget.dependencies.service.invokeAction(
        'proactive',
        'first_day',
      );
      if (!mounted || out is! Map || out['started'] != true) return;
      await openPanel(context, SetupPanel(dependencies: widget.dependencies));
    } catch (_) {
      // No proactive work on this node.
    }
  }

  bool get _desktop => AppWindowClass.of(context).hasNavigationRail;

  int get _selectedDestination => _destination.index;

  void _selectDestination(int index) {
    if (index < 0 || index >= _ShellDestination.values.length) return;
    setState(() {
      _destination = _ShellDestination.values[index];
      _inWorkspace = false;
    });
  }

  void _openWorkspace(String name) {
    _openWorkspaceWithId(name, spaceId: '');
  }

  /// Opens [name]. Desktop windows keep the shell around the workspace;
  /// compact windows still push the workspace full-screen.
  Future<void> _openWorkspaceWithId(String name, {String spaceId = ''}) async {
    if (!_desktop) {
      _workspace = name;
      _initialSpaceId = spaceId.isEmpty ? null : spaceId;
      _initialRoom = null;
      _initialRoomId = null;
      return _pushWorkspace();
    }
    await workspace_entry.loadWorkspace();
    if (!mounted) return;
    setState(() {
      _workspace = name;
      _initialSpaceId = spaceId.isEmpty ? null : spaceId;
      _initialRoom = null;
      _initialRoomId = null;
      _workspaceEpoch++;
      _inWorkspace = true;
      _destination = _ShellDestination.chats;
    });
  }

  /// Opens [name] with the room from the home chats list already selected.
  void _openWorkspaceRoom(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  ) {
    if (!_desktop) {
      _workspace = spaceName;
      _initialSpaceId = spaceId.isEmpty ? null : spaceId;
      _initialRoom = roomName;
      _initialRoomId = roomId;
      unawaited(_pushWorkspace());
      return;
    }
    unawaited(_openDesktopRoom(spaceId, spaceName, roomName, roomId));
  }

  Future<void> _openDesktopRoom(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  ) async {
    await workspace_entry.loadWorkspace();
    if (!mounted) return;
    setState(() {
      _workspace = spaceName;
      _initialSpaceId = spaceId.isEmpty ? null : spaceId;
      _initialRoom = roomName;
      _initialRoomId = roomId;
      _workspaceEpoch++;
      _inWorkspace = true;
      _destination = _ShellDestination.chats;
    });
  }

  /// Whether a workspace route is already on the stack (compact windows), so
  /// a double tap cannot push a second desk.
  bool _workspacePushed = false;

  /// Pushes the workspace desk above Home on compact windows, exactly like a
  /// direct chat: a normal page route that Home stays under, and that back
  /// (system or the header's back control) pops one step. The workspace
  /// library is deferred so Pulse/login do not download the desk + tools +
  /// Elpian stack until a space is opened.
  Future<void> _pushWorkspace() async {
    if (_workspacePushed) return;
    _workspacePushed = true;
    try {
      await workspace_entry.loadWorkspace();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'workspace'),
          builder: (context) => workspace_entry.workspaceScreen(
            key: ValueKey(
              'workspace-desk-$_workspace-${_initialSpaceId ?? ''}-'
              '${_initialRoomId ?? _initialRoom ?? ''}',
            ),
            dependencies: widget.dependencies,
            initialWorkspace: _workspace,
            initialSpaceId: _initialSpaceId,
            initialRoom: _initialRoom,
            initialRoomId: _initialRoomId,
            onBackToFeed: _popWorkspace,
            onWorkspaceChanged: _setWorkspace,
          ),
        ),
      );
    } finally {
      _workspacePushed = false;
      _onReturnedHome();
    }
  }

  /// Back from a pushed workspace: one step, like leaving a direct chat.
  void _popWorkspace() {
    if (!mounted) return;
    unawaited(Navigator.of(context).maybePop());
  }

  /// After any pop back to Home (Home control or system back), land on chats
  /// and retarget the gadgets manager to account / universal gadgets only.
  void _onReturnedHome() {
    if (!mounted) return;
    setState(() => _mobileTab = HomeMobileTab.chats);
    GadgetsScope.maybeOf(context)?.attach();
  }

  /// Workspace Home: pop every route above the feed, or leave the docked
  /// workspace on desktop. Home stays the first route — never push or
  /// replace it.
  void _popToHome() {
    if (!mounted) return;
    if (_desktop) {
      setState(() {
        _inWorkspace = false;
        _destination = _ShellDestination.chats;
      });
      GadgetsScope.maybeOf(context)?.attach();
      return;
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  void _setWorkspace(String name) => setState(() => _workspace = name);

  void _openSearch() {
    unawaited(
      workspace_entry.showExplore(
        context,
        widget.dependencies,
        onOpenSpace: (name) => unawaited(_openWorkspaceWithId(name)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final windowClass = AppWindowClass.of(context);
    if (!windowClass.hasNavigationRail) {
      // Compact: the phone shell owns its own bottom navigation.
      return SearchFeedScreen(
        key: ValueKey('search-feed-$_workspace-$_mobileTab'),
        dependencies: widget.dependencies,
        workspace: _workspace,
        onOpenWorkspace: _openWorkspace,
        onOpenSpaceRoom: (spaceId, spaceName, roomName, roomId) =>
            _openWorkspaceRoom(spaceId, spaceName, roomName, roomId),
        initialMobileTab: _mobileTab,
      );
    }
    return AppWindowScope(
      widthClass: windowClass,
      heightClass: AppHeightClass.fromHeight(MediaQuery.sizeOf(context).height),
      child: _DesktopShell(
        selectedIndex: _selectedDestination,
        onDestinationSelected: _selectDestination,
        onSearch: _openSearch,
        onAssistant: () => unawaited(_openAssistant()),
        body: AppContentMedia(child: _desktopBody(windowClass)),
      ),
    );
  }

  Widget _desktopBody(AppWindowClass windowClass) {
    if (_inWorkspace) {
      return workspace_entry.workspaceScreen(
        key: ValueKey('workspace-desk-$_workspaceEpoch'),
        dependencies: widget.dependencies,
        initialWorkspace: _workspace,
        initialSpaceId: _initialSpaceId,
        initialRoom: _initialRoom,
        initialRoomId: _initialRoomId,
        onBackToFeed: _popToHome,
        onWorkspaceChanged: _setWorkspace,
        desktopShell: true,
      );
    }
    switch (_destination) {
      case _ShellDestination.explore:
        return SearchFeedScreen(
          key: ValueKey('search-feed-desktop-$_workspace'),
          dependencies: widget.dependencies,
          workspace: _workspace,
          desktopShell: true,
          assistantAsks: _assistantAsks,
          onOpenWorkspace: _openWorkspace,
          onOpenSpaceRoom: (spaceId, spaceName, roomName, roomId) =>
              _openWorkspaceRoom(spaceId, spaceName, roomName, roomId),
          initialMobileTab: _mobileTab,
        );
      case _ShellDestination.chats:
        return ChatsPage(
          dependencies: widget.dependencies,
          onOpenSpaceRoom: _openWorkspaceRoom,
          onOpenWorkspace: _openWorkspace,
          assistantAsks: _assistantAsks,
        );
      case _ShellDestination.you:
        return ListenableBuilder(
          listenable: widget.dependencies.sessionController,
          builder: (context, _) => ColoredBox(
            color: context.surfaceColor(SurfaceRole.page),
            child: ThemeSlotHost(
              slot: FeatureSlots.homeYou,
              child: PlaceAccent(ColorProps.settings, child: YouSettingsTab(
                dependencies: widget.dependencies,
                topInset: 0,
                bottomInset: 32,
                paneTop: PageTop(
                  title: context.l10n.you,
                  actions: [
                    NotificationsBell(
                      dependencies: widget.dependencies,
                      onOpenSpace: _openWorkspace,
                    ),
                  ],
                ),
                onOpenWidgets: () => unawaited(
                  showWidgetsLibrary(
                    context,
                    widget.dependencies,
                    onOpenSpace: _openWorkspace,
                  ),
                ),
              )),
            ),
          ),
        );
    }
  }
}

class _Bell extends ChangeNotifier {
  void ring() => notifyListeners();
}

/// The wide shell: a docked navigation rail around the
/// destination body, with standard keyboard shortcuts.
class _DesktopShell extends StatelessWidget {
  const _DesktopShell({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onSearch,
    required this.onAssistant,
    required this.body,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onSearch;
  final VoidCallback onAssistant;
  final Widget body;

  static List<AppDestination> get _destinations => <AppDestination>[
    AppDestination(label: appL10n.chats, icon: AppIcons.chat),
    AppDestination(label: appL10n.explore, icon: AppIcons.compass),
    AppDestination(label: appL10n.you, icon: AppIcons.person),
  ];

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): onSearch,
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): onSearch,
      const SingleActivator(LogicalKeyboardKey.comma, meta: true): () =>
          onDestinationSelected(_ShellDestination.you.index),
      const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
          onDestinationSelected(_ShellDestination.you.index),
    };
    for (var i = 0; i < _destinations.length; i++) {
      final index = i;
      final key = switch (i) {
        0 => LogicalKeyboardKey.digit1,
        1 => LogicalKeyboardKey.digit2,
        2 => LogicalKeyboardKey.digit3,
        3 => LogicalKeyboardKey.digit4,
        _ => LogicalKeyboardKey.digit5,
      };
      bindings[SingleActivator(key, meta: true)] = () =>
          onDestinationSelected(index);
      bindings[SingleActivator(key, control: true)] = () =>
          onDestinationSelected(index);
    }
    return bindings;
  }

  @override
  Widget build(BuildContext context) {
    final railLast = context.style(LayoutProps.rail) == Side.end;
    // One key, so that a theme with the rail on the other side moves it.
    final rail = AppRail(
      key: const ValueKey('rail'),
      destinations: _destinations,
      selectedIndex: selectedIndex,
      onSelect: onDestinationSelected,
      onAssistant: onAssistant,
    );
    return CallbackShortcuts(
      bindings: _shortcuts,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: context.surfaceColor(SurfaceRole.page),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!railLast) rail,
              Expanded(child: body),
              if (railLast) rail,
            ],
          ),
        ),
      ),
    );
  }
}

/// The places of the app at the side of a tablet or a desktop window, with the
/// assistant over them.
class AppRail extends StatelessWidget {
  const AppRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAssistant,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAssistant;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: context.surfaceColor(SurfaceRole.pane),
      child: Container(
        width: AppLayout.navigationRailWidth,
        decoration: BoxDecoration(
          border: context.style(LayoutProps.rail) == Side.end
              ? BorderDirectional(start: BorderSide(color: p.paneLine))
              : BorderDirectional(end: BorderSide(color: p.paneLine)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: context.insets(const EdgeInsets.only(top: 16, bottom: 16)),
            child: Column(
              spacing: context.space(14),
              children: [
                Tooltip(
                  message: appL10n.data('Assistant'),
                  child: Semantics(
                    button: true,
                    label: appL10n.data('Assistant'),
                    excludeSemantics: true,
                    child: Material(
                      key: const ValueKey('rail-assistant'),
                      color: p.card,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onAssistant,
                        child: const SizedBox.square(
                          dimension: 52,
                          child: Center(child: DecillionPet(size: 38)),
                        ),
                      ),
                    ),
                  ),
                ),
                for (final (i, d) in destinations.indexed)
                  _RailItem(
                    destination: d,
                    selected: i == selectedIndex,
                    onTap: () => onSelect(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = selected
        ? context.style(ColorProps.navigation) ?? p.onSoft
        : p.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(context.corners(16)),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: context.motion(200),
                width: 56,
                height: 32,
                decoration: ShapeDecoration(
                  color: selected ? p.soft : p.soft.withValues(alpha: 0),
                  shape: context.style.shape(
                    math.min(16, context.style(ShapeProps.tabs)),
                  ),
                ),
                child: Icon(destination.icon, size: context.iconSize(22), color: ink),
              ),
              SizedBox(height: context.space(3)),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.text.small,
                  fontWeight: selected ? context.weight(700) : context.weight(500),
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
