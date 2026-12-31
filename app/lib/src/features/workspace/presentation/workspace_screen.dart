import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart' show inlineText;
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/layout/feature_visibility.dart';
import '../../../design/layout/split_pane.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/floating_chat_header.dart';
import '../../../design/widgets/glow_painter.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/workspace_panel_motion.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/library_presence.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/navigation/chat_parts.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/floating_app_bar_layout.dart';
import '../../../shared/widgets/report_form.dart';
import '../../../shared/widgets/workspace_header.dart';
import '../../conversation/presentation/conversation.dart';
import '../../conversation/presentation/widgets/new_room_form.dart';
import '../../conversation/presentation/widgets/room_chat.dart';
import '../../conversation/presentation/widgets/room_chat_chrome.dart';
import '../../desk/data/desk_api.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk/presentation/desk_layout_switch.dart';
import '../../gadgets/presentation/gadgets.dart';
import '../../gadgets/presentation/gadgets_overlay.dart';
import '../../tools/presentation/connect/add_app.dart';
import '../../tools/presentation/connect/mcp_connect_form.dart';
import 'library_scaffold.dart';
import 'profile/space_profile.dart';
import 'workspace.dart';
import 'workspace_desk.dart';
import 'workspace_desk_windows.dart';
import 'workspace_library.dart';
import 'workspace_library_flyout.dart';
import 'workspace_social.dart';

export '../../tools/presentation/app_screen.dart';
export 'profile/account_profile.dart' show AccountFollows;
export 'profile/entity_profile.dart';
// The rest of what opens with this part of the app, which loads when it is
// first needed.
export 'workspace_explore.dart';
export 'workspace_search_cards.dart' show PostPage;
export 'workspace_social.dart' show SpaceFeedPage;

part 'workspace_screen/header.dart';
part 'workspace_screen/layouts.dart';
part 'workspace_screen/room_actions.dart';
part 'workspace_screen/state.dart';

/// The page of a space shows [room] ("" for the feed) on [thread] ("" for the
/// main one). [corrected]: nobody went there, what the address named is gone.
typedef OnSpacePlace = void Function(String room, String thread, {required bool corrected});

class WorkspaceScreen extends ConsumerStatefulWidget {
  const WorkspaceScreen({
    super.key,
    this.spaceId = '',
    this.name = '',
    this.roomId = '',
    this.threadId = '',
    this.onPlace,
    this.onLeave,
    this.desktopShell = false,
  });

  /// The space, by its id; without one, the one called [name], which is also
  /// what is shown until the space is known.
  final String spaceId;
  final String name;

  /// The room that is open; "" for the feed of the space. It follows the
  /// address of the page: another room given here opens in place.
  final String roomId;

  /// The thread of the room that is open; "" for its main one.
  final String threadId;

  /// The page shows another place of the space than it was given.
  final OnSpacePlace? onPlace;

  /// The way back to the chats, where the space is a page over them.
  final VoidCallback? onLeave;

  /// The shell already docked a navigation rail and owns the window chrome.
  /// The workspace then always uses a desktop pane layout, even when the
  /// remaining content box is narrower than the compact breakpoint.
  final bool desktopShell;
  @override
  ConsumerState<WorkspaceScreen> createState() => WorkspaceScreenState();
}

class WorkspaceScreenState extends _WorkspaceScreenBase
    with _WorkspaceScreenRoomActions, _WorkspaceScreenHeader, _WorkspaceScreenLayouts {
  /// Keeps the chat's state when the desk appears and the chat moves into a pane or a page.
  @override
  GlobalKey _chatKeyFor(String kind) => _chatKeys.putIfAbsent(kind, () => GlobalKey(debugLabel: 'room-chat-$kind'));

  @override
  String get _deskKey => '${_open.spaceId}/${_open.roomId}';

  void _deskChanged() {
    final has =
        deskController.hasContent &&
        !FeatureVisibility.hidden(FeatureVisibility.desk, _deskKey, deskController.state.version);
    if (has == _hasDesk || !mounted) return;
    if (has) {
      // The pages of the phone are new: they start where the person is.
      final before = mobilePages;
      mobilePages = PageController(initialPage: _mobilePage);
      WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
    }
    setState(() => _hasDesk = has);
    // It starts on the desk again when that comes back. Until the desk is read
    // it is only not known yet, and the address may name a part of the page.
    if (!has && deskController.loaded) parts.show(null);
  }

  /// Another part is shown: by the person, or by the address.
  void _partChanged() {
    if (!mounted) return;
    setState(() {});
    if (mobilePages.hasClients && !mobilePages.position.isScrollingNotifier.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && mobilePages.hasClients && !mobilePages.position.isScrollingNotifier.value) {
          mobilePages.jumpToPage(_mobilePage);
        }
      });
    }
  }

  void _chromeChanged() {
    if (mounted) setState(() {});
  }

  /// True only for the compact phone shell. A desktop shell keeps the
  /// workspace in its pane layout even when the rail leaves less than 840px.
  @override
  bool get _compact => !widget.desktopShell && MediaQuery.sizeOf(context).width < Breakpoints.expanded;

  @override
  void initState() {
    super.initState();
    ref.listenManual(_provider, _moved);
    unawaited(_follow(_does.opened));
    deskController.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_chromeChanged);
    _chrome.addListener(_chromeChanged);
    parts.addListener(_partChanged);
    workspaceMotion.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    parts.follow(context);
  }

  @override
  void didUpdateWidget(WorkspaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.roomId == oldWidget.roomId && widget.threadId == oldWidget.threadId) return;
    // Not while building: the page shows what the provider has.
    unawaited(_follow(Future.microtask(() => mounted ? _does.openAt(widget.roomId, widget.threadId) : null)));
  }

  /// What the address names is being opened: until then the page tells nobody
  /// where it is.
  Future<void>? _following;

  Future<void> _follow(Future<void> opening) async {
    _following = opening;
    await opening;
    if (!mounted || _following != opening) return;
    _following = null;
    if (_open.rooms.isNotEmpty) _tellPlace(corrected: true);
  }

  void _tellPlace({required bool corrected}) {
    final OpenWorkspace(:roomId, :threadId) = _open;
    if (roomId == widget.roomId && threadId == widget.threadId) return;
    widget.onPlace?.call(roomId, threadId, corrected: corrected);
  }

  /// The address, the desk and the gadgets go along to another room or space.
  void _moved(OpenWorkspace? from, OpenWorkspace to) {
    final moved = from?.roomId != to.roomId || from?.threadId != to.threadId;
    if (moved && _following == null) _tellPlace(corrected: false);
    if (from?.spaceId != to.spaceId) ref.read(gadgetsProvider.notifier).attach(spaceId: to.spaceId);
    if (from?.spaceId != to.spaceId || from?.roomId != to.roomId) {
      deskController.attach(to.spaceId, to.roomId);
    }
  }

  /// Leaves for the feed the way a workspace switch leaves: the panels move
  /// out, then the feed moves in.
  @override
  Future<void> _leaveToFeed() async {
    final leave = widget.onLeave;
    if (leave == null || workspaceMotion.isAnimating) return;
    await workspaceMotion.reverse();
    if (mounted) leave();
  }

  @override
  void dispose() {
    deskController.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_chromeChanged);
    _chrome.removeListener(_chromeChanged);
    parts.dispose();
    deskController.dispose();
    mobilePages.dispose();
    workspaceMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = ref.watch(_provider), room = open.room, spaceId = open.spaceId;
    final colors = Theme.of(context).colorScheme;
    final compact = _compact;
    // The desk is reachable from the chat (pages agents share open on it).
    return DeskScope(
      controller: deskController,
      child: MouseRegion(
        onHover: (e) => setState(() => pointer = e.position),
        child: LibraryScaffold(
          parts: parts,
          library: compact ? (_) => SafeArea(child: _libraryPanel(floating: false)) : null,
          body: Stack(
            children: [
              if (compact && ThemeChrome.paintsAtmosphere(context))
                Positioned.fill(child: CustomPaint(painter: GlowPainter(colors.primary, colors.tertiary))),
              // Content fills the safe area; desk / feed / chat reserve the
              // floating app-bar inset inside themselves so scroll passes under.
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // A room on a phone has the same bar as a messenger chat.
                    final roomPhone = room != null && (compact || MediaQuery.sizeOf(context).width < 720);
                    final appBarInset = roomPhone
                        ? _phoneBarHeight
                        : FloatingAppBarLayout.contentInsetOf(context, compact);
                    final usePanes =
                        !compact && box.maxWidth >= 720 && !AppHeightClass.fromHeight(box.maxHeight).isCompact;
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
                    final social = room == null
                        ? SocialFeed(
                            key: ValueKey('space-feed-$spaceId'),
                            workspace: open.name,
                            spaceId: spaceId,
                            flat: true,
                          )
                        : _conversation();
                    final desk = CenterDesk(
                      workspace: open.name,
                      room: room,
                      pointer: pointer,
                      controller: deskController,
                      spaceId: spaceId,
                      roomId: open.roomId,
                      board: true,
                    );
                    return DeskWindowPortal(
                      layer: DeskFloatLayer(controller: deskController, spaceId: spaceId, roomId: open.roomId),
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
                                            AppLayout.roomDeskPaneWidth(innerWidth: total, libraryWidth: 0),
                                        main: AppPane(
                                          child: KeyedSubtree(key: _chatKeyFor('d'), child: social),
                                        ),
                                        side: AppPane(child: desk),
                                      )
                                    : AppPane(
                                        child: KeyedSubtree(key: _chatKeyFor('d'), child: social),
                                      ),
                                SpaceLibraryFlyout(
                                  open: parts.libraryOpen,
                                  onDismiss: () => parts.openLibrary(open: false),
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
              if (spaceId.isNotEmpty)
                Positioned.fill(
                  child: WorkspaceGadgets(spaceId: spaceId, roomId: open.roomId),
                ),
              if (compact ||
                  MediaQuery.sizeOf(context).width < 720 ||
                  AppHeightClass.fromHeight(MediaQuery.sizeOf(context).height).isCompact)
                SafeArea(bottom: false, child: _workspaceHeader(context, compact)),
            ],
          ),
        ),
      ),
    );
  }
}
