import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/layout/feature_visibility.dart';
import '../../../design/layout/split_pane.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/floating_chat_header.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/glow_painter.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/workspace_header.dart';
import '../../../design/widgets/workspace_panel_motion.dart';
import '../../../shared/library_presence.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk/presentation/desk_layout_switch.dart';
import '../../files/presentation/file_viewer.dart';
import '../../gadgets/presentation/gadgets_controller.dart';
import '../../gadgets/presentation/gadgets_overlay.dart';
import '../../../core/l10n/inline_text.dart' show inlineText;
import '../../../shared/widgets/report_dialog.dart';
import '../../conversation/presentation/widgets/new_room_dialog.dart';
import '../../conversation/presentation/widgets/room_chat.dart';
import '../../tools/presentation/connect/add_app.dart';
import '../../tools/presentation/connect/mcp_connect_dialog.dart';
import '../../tools/presentation/app_frontend_screen.dart';
import '../../tools/presentation/tool_screen.dart';
import 'space_settings_panel.dart';
import 'workspace_controller.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../conversation/presentation/widgets/room_chat_chrome.dart';
import 'workspace_social.dart';
import '../../../design/widgets/page_tiles.dart';
import 'workspace_library_flyout.dart';
import '../../../shared/widgets/floating_app_bar_layout.dart';
import 'workspace_desk.dart';
import 'workspace_library.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../domain/models/room_message.dart';
import 'workspace_explore.dart';
import 'workspace_desk_windows.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/customization/props/color_props.dart';

// The rest of what opens with this part of the app, which loads when it is
// first needed.
export 'workspace_explore.dart';
export 'workspace_profile.dart';

part 'workspace_screen/header.dart';
part 'workspace_screen/layouts.dart';
part 'workspace_screen/room_actions.dart';
part 'workspace_screen/state.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.dependencies,
    this.initialWorkspace = 'Home',
    this.initialSpaceId,
    this.initialRoom,
    this.initialRoomId,
    this.onBackToFeed,
    this.onWorkspaceChanged,
    this.desktopShell = false,
  });
  final AppDependencies dependencies;
  final String initialWorkspace;

  /// The shell already docked a navigation rail and owns the window chrome.
  /// The workspace then always uses a desktop pane layout, even when the
  /// remaining content box is narrower than the compact breakpoint.
  final bool desktopShell;

  /// Space id when opening from chats (preferred over [initialWorkspace] name).
  final String? initialSpaceId;

  /// Room to open once this workspace's rooms have loaded. [initialRoomId]
  /// wins when it matches; [initialRoom] is the room's name.
  final String? initialRoom;
  final String? initialRoomId;
  final VoidCallback? onBackToFeed;
  final ValueChanged<String>? onWorkspaceChanged;
  @override
  State<WorkspaceScreen> createState() => WorkspaceScreenState();
}

class WorkspaceScreenState extends _WorkspaceScreenBase
    with
        _WorkspaceScreenRoomActions,
        _WorkspaceScreenHeader,
        _WorkspaceScreenLayouts {
  /// Keeps the chat's state when the desk appears and the chat moves into a pane or a page.
  @override
  GlobalKey _chatKeyFor(String kind) => _chatKeys.putIfAbsent(
    kind,
    () => GlobalKey(debugLabel: 'room-chat-$kind'),
  );

  @override
  String get _deskKey =>
      '${session.spaceFor(workspace)?.id ?? workspace}/${session.currentRoomId}';

  void _deskChanged() {
    final has =
        deskController.hasContent &&
        !FeatureVisibility.hidden(
          FeatureVisibility.desk,
          _deskKey,
          deskController.state.version,
        );
    if (has == _hasDesk || !mounted) return;
    // The phone's pages start on the desk when it comes back, so the tabs and the page agree.
    if (has) session.setMobilePage(0);
    setState(() => _hasDesk = has);
  }

  void _chromeChanged() {
    if (mounted) setState(() {});
  }

  /// True only for the compact phone shell. A desktop shell keeps the
  /// workspace in its pane layout even when the rail leaves less than 840px.
  @override
  bool get _compact =>
      !widget.desktopShell &&
      MediaQuery.sizeOf(context).width < Breakpoints.expanded;

  // Convenience accessors so build/parts keep short field names.
  @override
  String get workspace => session.workspace;

  @override
  String? get room => session.room;

  @override
  int get libraryTab => session.libraryTab;

  @override
  int get mobilePage => session.mobilePage;

  @override
  List<Bot> get bots => session.bots;

  @override
  List<Bot> get spaceBots => session.spaceBots;

  @override
  DeskController get deskController => session.deskController;

  @override
  List<String> get rooms => session.rooms;

  @override
  List<RoomMessage> get chatMessages => session.chatMessages;

  @override
  bool get chatHasMore => session.chatHasMore;

  @override
  bool get chatLoadingOlder => session.chatLoadingOlder;

  @override
  void initState() {
    super.initState();
    session = WorkspaceController(
      dependencies: widget.dependencies,
      initialWorkspace: widget.initialWorkspace,
      initialSpaceId: widget.initialSpaceId,
      initialRoom: widget.initialRoom,
      initialRoomId: widget.initialRoomId,
      onWorkspaceChanged: widget.onWorkspaceChanged,
      onAttachGadgets: _attachGadgets,
    );
    session.addListener(_onSession);
    deskController.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_chromeChanged);
    _chrome.addListener(_chromeChanged);
    session.start();
    workspaceMotion.forward();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  /// Leaves for the feed the way a workspace switch leaves: the panels move
  /// out, then the feed moves in.
  @override
  Future<void> _leaveToFeed() async {
    final toFeed = widget.onBackToFeed;
    if (toFeed == null || workspaceMotion.isAnimating) return;
    await workspaceMotion.reverse();
    if (mounted) toFeed();
  }

  @override
  void dispose() {
    deskController.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_chromeChanged);
    _chrome.removeListener(_chromeChanged);
    session.removeListener(_onSession);
    session.dispose();
    mobilePages.dispose();
    workspaceMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = _compact;
    // The desk is reachable from the chat (pages agents share open on it).
    return DeskScope(
      controller: deskController,
      child: MouseRegion(
        onHover: (e) => setState(() => pointer = e.position),
        child: Scaffold(
          key: scaffoldKey,
          drawer: compact
              ? Drawer(
                  backgroundColor: Colors.transparent,
                  width: math.min(340, MediaQuery.sizeOf(context).width * .88),
                  child: GlassDrawerSurface(
                    child: SafeArea(child: _libraryPanel(floating: false)),
                  ),
                )
              : null,
          body: Stack(
            children: [
              if (compact && ThemeChrome.paintsAtmosphere(context))
                Positioned.fill(
                  child: CustomPaint(
                    painter: GlowPainter(colors.primary, colors.tertiary),
                  ),
                ),
              // Content fills the safe area; desk / feed / chat reserve the
              // floating app-bar inset inside themselves so scroll passes under.
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // A room on a phone has the same bar as a messenger chat.
                    final roomPhone =
                        room != null &&
                        (compact || MediaQuery.sizeOf(context).width < 720);
                    final appBarInset = roomPhone
                        ? _phoneBarHeight
                        : FloatingAppBarLayout.contentInsetOf(context, compact);
                    final usePanes =
                        !compact &&
                        box.maxWidth >= 720 &&
                        !AppHeightClass.fromHeight(box.maxHeight).isCompact;
                    if (!usePanes) {
                      return WorkspacePanelMotion(
                        animation: workspaceMotion,
                        hiddenOffset: WorkspacePanelMotions.mobileOffset,
                        scaleFrom: WorkspacePanelMotions.mobileScale,
                        child: _mobile(appBarInset: appBarInset),
                      );
                    }
                    // The library opens from the bar. Its old column is
                    // part of the chat. The desk starts on the right; its
                    // width and side are the person's to change.
                    final spaceId = session.spaceFor(workspace)?.id ?? '';
                    final social = room == null
                        ? SocialFeed(
                            key: ValueKey('space-feed-$spaceId'),
                            workspace: workspace,
                            dependencies: widget.dependencies,
                            spaceId: spaceId,
                            flat: true,
                          )
                        : PlaceAccent(ColorProps.chat, child: RoomChat(
                            key: ValueKey('$spaceId/${session.currentRoomId}'),
                            room: room!,
                            messages: chatMessages,
                            working: session.workingAgent,
                            workingDetail: session.workingDetail,
                            me:
                                widget
                                    .dependencies
                                    .sessionController
                                    .session
                                    ?.accountId ??
                                '',
                            dependencies: widget.dependencies,
                            spaceId: spaceId,
                            roomId: session.chatRoomId,
                            suggestions:
                                session.spaceFor(workspace)?.home ?? false,
                            threadRoomId: session.currentRoomId,
                            threadTitle:
                                session
                                    .roomThreads[session.currentRoomId]
                                    ?.title ??
                                '',
                            onThread: session.switchThread,
                            chrome: _chrome,
                            showListHeader: false,
                            mentionable: spaceBots
                                .where((b) => b.isAgent)
                                .toList(),
                            onSend: _sendRoomMessage,
                            onEdit: _editRoomMessage,
                            onDelete: _deleteRoomMessage,
                            onReport: _reportRoomMessage,
                            canModerate: session.canManageTasks,
                            hasMore: chatHasMore,
                            loadingOlder: chatLoadingOlder,
                            onLoadOlder: session.loadOlderRoomMessages,
                            flat: true,
                          ));
                    final desk = CenterDesk(
                      workspace: workspace,
                      room: room,
                      pointer: pointer,
                      controller: deskController,
                      dependencies: widget.dependencies,
                      spaceId: spaceId,
                      roomId: session.currentRoomId,
                      board: true,
                    );
                    return DeskWindowPortal(
                      layer: DeskFloatLayer(
                        controller: deskController,
                        dependencies: widget.dependencies,
                        spaceId: spaceId,
                        roomId: session.currentRoomId,
                      ),
                      child: Column(
                        children: [
                          _workspaceHeader(context, compact, anchored: true),
                          Expanded(
                            child: Stack(
                              children: [
                                _hasDesk
                                    ? SplitPane(
                                        storageKey: 'desk.room',
                                        sideLabel: context.l10n.desk,
                                        swappable: true,
                                        minSideWidth: 220,
                                        minMainWidth: 320,
                                        defaultSideWidth: (total) =>
                                            AppLayout.roomDeskPaneWidth(
                                              innerWidth: total,
                                              libraryWidth: 0,
                                            ),
                                        main: AppPane(
                                          child: KeyedSubtree(
                                            key: _chatKeyFor('d'),
                                            child: social,
                                          ),
                                        ),
                                        side: AppPane(child: desk),
                                      )
                                    : AppPane(
                                        child: KeyedSubtree(
                                          key: _chatKeyFor('d'),
                                          child: social,
                                        ),
                                      ),
                                SpaceLibraryFlyout(
                                  open: _libraryOpen,
                                  onDismiss: () =>
                                      setState(() => _libraryOpen = false),
                                  builder: (_) => _libraryPanel(floating: true),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              // Space gadgets float over left panel, chat and desk together —
              // one shared layer, not clipped to a single panel.
              if ((session.spaceFor(workspace)?.id ?? '').isNotEmpty)
                Positioned.fill(
                  child: WorkspaceGadgets(
                    dependencies: widget.dependencies,
                    spaceId: session.spaceFor(workspace)!.id,
                    roomId: session.currentRoomId,
                  ),
                ),
              if (compact ||
                  MediaQuery.sizeOf(context).width < 720 ||
                  AppHeightClass.fromHeight(
                    MediaQuery.sizeOf(context).height,
                  ).isCompact)
                SafeArea(
                  bottom: false,
                  child: _workspaceHeader(context, compact),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const hallRoom = WorkspaceController.hallRoom;

