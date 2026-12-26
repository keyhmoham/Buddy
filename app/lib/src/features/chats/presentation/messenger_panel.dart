import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/theme/liquid_glass_style.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/messenger.dart'
    show BridgedChat, MessengerPlatform, PersonRef;
import '../../../domain/models/space.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../settings/presentation/profile_menu.dart' show openMessengerSettings;
import '../../../design/widgets/skeleton.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/connected_messengers_page.dart' show MessengersPanel;
import '../../messengers/presentation/groups/new_group_page.dart';
import '../../messengers/presentation/network_badges.dart';
import '../../messengers/presentation/network_mark.dart';
import '../../messengers/presentation/new_messenger_chat.dart';
import 'chat_page.dart';
import 'requests_panel.dart';
import '../../../core/utils/active_timer.dart';
import 'chat_list_tiles.dart';
import '../../../shared/widgets/workspace_picker.dart';
import 'messenger_chrome.dart';
import 'chat_list_entries.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/chat_summary.dart';
import 'new_chat_page.dart';

part 'messenger_panel/actions.dart';
part 'messenger_panel/filtering.dart';
part 'messenger_panel/loading.dart';
part 'messenger_panel/rows.dart';
part 'messenger_panel/state.dart';

/// Opens the messenger: a bottom sheet on phones, a full-height sheet stuck
/// to the trailing edge on wider screens.
Future<void> showMessenger(
  BuildContext context,
  AppDependencies dependencies,
) => showFloatingPanel(
  context,
  MessengerPanel(dependencies: dependencies),
  maxWidth: 760,
  barrierLabel: context.l10n.closeMessages,
);

/// Every conversation of the account in one place, like a messenger: direct
/// chats with people and agents, and one row per project. A project's rooms
/// stay folded under that row until it is expanded. From the home chats list,
/// each room opens that room in its workspace. Elsewhere, a room still opens
/// as a chat.
///
/// With [embedded] the list is a home-shell tab (no close control); the
/// sheet/dialog form still uses [showMessenger]. The sheet owns the glass
/// ([AppSheetScope]); this panel's body stays transparent.
/// With [dense] chrome and rows shrink for a narrow desktop rail — not for
/// the full-width mobile chats tab.
class MessengerPanel extends StatefulWidget {
  const MessengerPanel({
    super.key,
    required this.dependencies,
    this.embedded = false,
    this.dense = false,
    this.topContentInset = 0,
    this.bell,
    this.ownNavigator = true,
    this.onOpenSpaceRoom,
    this.onOpenWorkspace,
    this.onSelect,
  });

  final AppDependencies dependencies;

  /// Home-shell tab: no close button.
  final bool embedded;

  /// Whether the panel hosts a navigator of its own, so the pages it opens (new
  /// chat, new group) slide in over the list *inside* the panel. That is right
  /// for the floating messenger and for the desktop list pane, which must not
  /// cover what is around them. It is wrong for the phone Chats tab: the home
  /// screen draws its app bar and tab pill over the tab bodies, so a page
  /// hosted inside the tab sits below them and they float over it. With `false`
  /// the panel opens everything on the app's navigator, above the whole home.
  final bool ownNavigator;

  /// Narrow desktop rail sizing; leave false on the mobile chats tab.
  final bool dense;

  /// Extra top padding inside the scroll (home floating app bar). Content
  /// starts clear of the bar and scrolls under it — same pattern as Explore.
  final double topContentInset;

  /// The way to the notifications, among the buttons of the title.
  final Widget? bell;

  /// Opens a project's room on the workspace page (its desk, chat, and the
  /// rest). Set on the home chats list. When null, a room still opens as a
  /// chat — the floating messenger. [spaceId] is preferred for loading rooms.
  final void Function(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  )?
  onOpenSpaceRoom;

  /// Opens a newly created space on the workspace page (same as picking it
  /// in the workspace switcher). Set on the home chats list.
  final ValueChanged<String>? onOpenWorkspace;

  /// Desktop list-detail: selecting a chat fills the detail pane instead of
  /// pushing a route or opening the workspace.
  final ValueChanged<ChatSummary>? onSelect;

  @override
  State<MessengerPanel> createState() => _MessengerPanelState();
}

class _MessengerPanelState extends State<MessengerPanel> {
  final _navigator = GlobalKey<NavigatorState>();
  late final _depth = _DepthObserver(() {
    if (mounted) setState(() {});
  });

  @override
  Widget build(BuildContext context) {
    if (!widget.ownNavigator) {
      // No navigator here: whatever the list opens goes to the app's own, over
      // the whole screen. The messenger still keeps its snack bars to itself.
      return ScaffoldMessenger(
        child: _ChatList(
          dependencies: widget.dependencies,
          embedded: widget.embedded,
          dense: widget.dense,
          topContentInset: widget.topContentInset,
          bell: widget.bell,
          onOpenSpaceRoom: widget.onOpenSpaceRoom,
          onOpenWorkspace: widget.onOpenWorkspace,
          onSelect: widget.onSelect,
        ),
      );
    }
    // The list and the chats share the panel: a chat slides in over the list
    // and back (or the system back gesture) returns to it. On the list, back
    // closes the panel as usual (unless this is an embedded home tab).
    final inChat = _depth.depth > 1;
    return PopScope(
      canPop: !inChat,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _navigator.currentState?.maybePop();
      },
      child: ScaffoldMessenger(
        child: Navigator(
          key: _navigator,
          observers: [_depth],
          onGenerateRoute: (_) {
            final list = _ChatList(
              dependencies: widget.dependencies,
              embedded: widget.embedded,
              dense: widget.dense,
              topContentInset: widget.topContentInset,
              bell: widget.bell,
              onOpenSpaceRoom: widget.onOpenSpaceRoom,
              onOpenWorkspace: widget.onOpenWorkspace,
              onSelect: widget.onSelect,
              onClose: widget.embedded
                  ? null
                  : () => Navigator.of(context).pop(),
            );
            // Embedded home tab: transparent route so the page glow shows.
            if (widget.embedded) {
              return PageRouteBuilder<void>(
                opaque: false,
                pageBuilder: (_, __, ___) => list,
              );
            }
            return MaterialPageRoute<void>(builder: (_) => list);
          },
        ),
      ),
    );
  }
}

/// Counts the routes of the messenger's own navigator.
class _DepthObserver extends NavigatorObserver {
  _DepthObserver(this.onChange);
  final VoidCallback onChange;
  int depth = 0;

  void _set(int value) {
    depth = value;
    // Navigator callbacks can arrive mid-build; rebuild after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(depth + 1);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(depth - 1);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(depth - 1);
}

class _ChatList extends StatefulWidget {
  const _ChatList({
    required this.dependencies,
    this.onClose,
    this.embedded = false,
    this.dense = false,
    this.topContentInset = 0,
    this.bell,
    this.onOpenSpaceRoom,
    this.onOpenWorkspace,
    this.onSelect,
  });

  final AppDependencies dependencies;

  /// See [MessengerPanel.bell].
  final Widget? bell;

  /// Null when the list is an embedded home tab (no close control).
  final VoidCallback? onClose;
  final bool embedded;

  /// Compact chrome for a desktop side rail.
  final bool dense;

  /// See [MessengerPanel.topContentInset].
  final double topContentInset;

  /// See [MessengerPanel.onOpenSpaceRoom].
  final void Function(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  )?
  onOpenSpaceRoom;

  /// See [MessengerPanel.onOpenWorkspace].
  final ValueChanged<String>? onOpenWorkspace;

  /// See [MessengerPanel.onSelect].
  final ValueChanged<ChatSummary>? onSelect;

  @override
  State<_ChatList> createState() => _ChatListState();
}

class _ChatListState extends _ChatListBase
    with
        _ChatListLoading,
        _ChatListActions,
        _ChatListFiltering,
        _ChatListRows {
  @override
  BuddyService get _service => widget.dependencies.service;

  @override
  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';

  @override
  void initState() {
    super.initState();
    unawaited(_showCached());
    _load();
    _poll = ActiveTimer.periodic(const Duration(seconds: 8), (_) => _load());
    final repo = widget.dependencies.messengers;
    if (repo != null) {
      _lastRepoSig = _repoSig();
      repo.addListener(_messengersChanged);
      // Counted before init so the repository starts the live feed as soon as it knows there is a gateway.
      _liveRetained = true;
      repo.retainLive();
      unawaited(repo.init());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _repoTimer?.cancel();
    _queryTimer?.cancel();
    final repo = widget.dependencies.messengers;
    repo?.removeListener(_messengersChanged);
    if (_liveRetained) repo?.releaseLive();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dense = widget.dense;
    final gutter = dense ? 12.0 : AppMetrics.gutter;
    final d = _d;
    final shown = d.shown;
    // Phone chats tab: header, search, filters, and rows share one scroll.
    // The desktop rail and the floating messenger keep that chrome fixed and
    // scroll only the list.
    // Beside a chat (the desktop split) the header and search stay put and only the list scrolls.
    final size = MediaQuery.sizeOf(context);
    final beside =
        size.width >= 720 && !AppHeightClass.fromHeight(size.height).isCompact;
    final pageScroll = widget.embedded && !dense && !beside;
    final top = AppMetrics.barTop + widget.topContentInset;
    // Phone chats tab: clear the floating tab pill.
    final listBottom = pageScroll
        ? 90 + MediaQuery.viewPaddingOf(context).bottom
        : 24.0;
    // A brand new account: nothing to list, so the messengers to connect take the place of the list,
    // and the search, badges and filter tabs (which have nothing to work on) go.
    final repo = widget.dependencies.messengers;
    final connectHome =
        !dense &&
        !_loading &&
        _error == null &&
        d.noChatItems &&
        !d.hasMessengers &&
        _query.isEmpty &&
        repo != null &&
        repo.available == true &&
        widget.dependencies.messengerApi != null;
    final connectPanel = connectHome
        ? KeyedSubtree(
            key: const ValueKey('connect-home'),
            child: MessengersPanel(
              repo: repo,
              api: widget.dependencies.messengerApi!,
              agents: widget.dependencies.agentApi,
            ),
          )
        : null;
    final waiting = _loading || _error != null || shown.isEmpty;
    final filters = _filters;
    final chrome = MessengerChrome(
      title: widget.embedded ? context.l10n.chats : context.l10n.messages,
      search: _search,
      onSearchChanged: _searchChanged,
      onClearSearch: () => setState(() {
        _search.clear();
        _query = '';
      }),
      filterIndex: math.max(0, filters.indexOf(_filter)),
      onFilter: (i) =>
          setState(() => _filter = filters[i.clamp(0, filters.length - 1)]),
      filterNames: [for (final f in filters) _filterName(context, f)],
      // Only what is new in all of them: how many chats there are says nothing.
      filterCounts: [
        for (final f in filters) f == ChatFilter.all ? d.unreadAll : 0,
      ],
      bell: widget.bell,
      onCompose: _composeMenu,
      onClose: widget.onClose,
      bare: connectHome,
      onConnect: widget.embedded && !connectHome
          ? () => unawaited(openMessengerSettings(context, widget.dependencies))
          : null,
      requests: _requests,
      onRequests: _requests <= 0
          ? null
          : () async {
              await showRequestsPanel(context, widget.dependencies);
              if (mounted) unawaited(_load());
            },
    );
    final networks = connectHome ? null : _networkFilter();
    final syncNotice = _syncNotice();

    if (pageScroll) {
      final glass = LiquidGlassStyle.enabled(context);
      // A glass pack paints its card with a shader, which cannot be cut into
      // lazily built rows, so there the card holds a window of rows that grows
      // as the end is reached.
      final list = glass
          ? SliverToBoxAdapter(
              child: ChatGroup(
                children: [
                  for (final e in shown.take(_glassWindow))
                    _rowFor(e, dense, grouped: true),
                ],
              ),
            )
          : DecoratedSliver(
              decoration: groupCardDecoration(context),
              sliver: SliverList.separated(
                itemCount: shown.length,
                itemBuilder: (context, i) =>
                    _rowFor(shown[i], dense, grouped: true),
                separatorBuilder: (context, i) => const RowLine(),
              ),
            );
      final windowed = glass && shown.length > _glassWindow;
      return Scaffold(
        // Host glass ([GlassSurface] / sheet / floating panel) paints the fill;
        // an opaque scaffold would hide the frost.
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          onRefresh: _load,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (windowed &&
                  n.metrics.axis == Axis.vertical &&
                  n.metrics.extentAfter < 900 &&
                  _glassWindow < shown.length) {
                // After this frame: a notification fires during layout.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _glassWindow += 40);
                });
              }
              return false;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, top, gutter, listBottom),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(child: chrome),
                      if (syncNotice != null)
                        SliverToBoxAdapter(child: syncNotice),
                      if (networks != null) SliverToBoxAdapter(child: networks),
                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      if (connectPanel != null)
                        SliverToBoxAdapter(child: connectPanel)
                      else if (waiting)
                        SliverToBoxAdapter(
                          child: _listPlaceholder(shown, expand: false),
                        )
                      else
                        list,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      // Host glass ([GlassSurface] / sheet / floating panel) paints the fill;
      // an opaque scaffold would hide the frost.
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: EdgeInsets.fromLTRB(gutter, top, gutter, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            chrome,
            if (syncNotice != null) syncNotice,
            if (networks != null) networks,
            const SizedBox(height: 8),
            Expanded(
              child: connectPanel != null
                  ? SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: listBottom),
                      child: connectPanel,
                    )
                  : waiting
                  ? _listPlaceholder(shown, expand: true)
                  : RefreshIndicator(
                      onRefresh: _load,
                      // The app's own design has one card for the rows, here too.
                      child: context.flatDesign && !dense
                          ? CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                SliverPadding(
                                  padding: EdgeInsets.only(bottom: listBottom),
                                  sliver: DecoratedSliver(
                                    decoration: groupCardDecoration(context),
                                    sliver: SliverList.separated(
                                      itemCount: shown.length,
                                      // Its own ink, or the card would cover the hover.
                                      itemBuilder: (context, i) => Material(
                                        type: MaterialType.transparency,
                                        child: _rowFor(
                                          shown[i],
                                          dense,
                                          grouped: true,
                                        ),
                                      ),
                                      separatorBuilder: (context, i) =>
                                          const RowLine(),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: EdgeInsets.only(bottom: listBottom),
                              itemCount: shown.length,
                              itemBuilder: (context, i) =>
                                  _rowFor(shown[i], dense),
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

