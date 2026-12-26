import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/design_palette.dart';
import '../../../core/theme/liquid_glass_style.dart';
import '../../../core/theme/theme_chrome.dart';
import '../../../core/theme/theme_roles.dart';
import '../../../core/theme/theme_surface.dart';
import '../../../data/models/bot.dart';
import '../../../data/models/messenger.dart'
    show BridgedChat, MessengerPlatform, PersonRef;
import '../../../data/models/space.dart';
import '../../../data/services/buddy_service.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../shared/widgets/design/page_parts.dart';
import '../../../shared/widgets/liquid_glass.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../../shared/widgets/profile_menu.dart' show openMessengerSettings;
import '../../../shared/widgets/segmented_tab_bar.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/sky_ui.dart';
import '../../../shared/widgets/workspace_header.dart'
    show promptCreateWorkspace;
import '../../bridges/bridged_summary.dart';
import '../../bridges/connected_messengers_page.dart' show MessengersPanel;
import '../../bridges/groups/new_group_page.dart';
import '../../bridges/network_badges.dart';
import '../../bridges/network_mark.dart';
import '../../bridges/new_messenger_chat.dart';
import '../../bridges/row_avatar.dart';
import '../../explore/explore_text.dart';
import '../../explore/network/found_sheets.dart';
import '../../search_feed/presentation/rich_post_parser.dart'
    show markupPreview;
import 'chat_page.dart';
import 'requests_panel.dart';
import '../../../core/utils/active_timer.dart';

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

/// Expo Home segments: All | Rooms | Personal (saved/Decillion excluded).
enum _Filter { all, personal, rooms, messengers }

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

class _ChatListState extends State<_ChatList> {
  final _search = TextEditingController();

  /// Decillion's own chats and projects.
  List<ChatSummary> _native = const [];

  /// A bridged chat's summary, kept as long as the chat object itself is the same one.
  final Expando<ChatSummary> _summaries = Expando<ChatSummary>(
    'bridged summary',
  );

  ChatSummary _summaryOf(BridgedChat c) => _summaries[c] ??= summaryOfBridged(
    c,
    imageUrl: widget.dependencies.messengerApi?.mediaUrlNow(c.avatar) ?? '',
  );

  /// The filters on offer: All, then each of the others only while it has a chat to show.
  List<_Filter> get _filters => [
    _Filter.all,
    for (final f in const [_Filter.personal, _Filter.rooms, _Filter.messengers])
      if (_count(f) > 0) f,
  ];

  String _filterName(BuildContext context, _Filter f) => switch (f) {
    _Filter.all => context.l10n.all,
    _Filter.personal => context.l10n.personal,
    _Filter.rooms => context.l10n.rooms,
    _Filter.messengers => context.l10n.messengers,
  };

  /// Owned agents keyed by bot id and account id, so a chat row uses the same
  /// face as the open conversation instead of a look seeded from the account.
  Map<String, Bot> _agents = const {};
  int _requests = 0;
  bool _loading = true;
  String? _error;
  _Filter _filter = _Filter.all;

  /// The messenger badge picked above the list (null: every chat).
  String? _network;
  Timer? _poll;
  bool _refreshing = false;

  /// Spaces whose rooms are spread open inside the list.
  final _openSpaces = <String>{};

  BuddyService get _service => widget.dependencies.service;
  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';

  /// The agent record behind a direct chat, when this account owns it.
  Bot? _agentFor(ChatSummary chat) {
    final peer = chat.peer;
    if (peer == null || !peer.isAgent) return null;
    if (peer.botId.isNotEmpty) {
      final byBot = _agents[peer.botId];
      if (byBot != null) return byBot;
    }
    return _agents[peer.id];
  }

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

  bool _liveRetained = false;
  int _nativeSig = 0;

  /// Bumped whenever [_native] or [_agents] is replaced.
  int _nativeGen = 0;

  /// What the list reads from the messenger repository. A typing dot or a message of an open chat
  /// changes nothing here, so such events no longer rebuild the list.
  int _repoSig() {
    final repo = widget.dependencies.messengers;
    if (repo == null) return 0;
    return Object.hash(
      identityHashCode(repo.chats),
      repo.available,
      repo.hasAccounts,
      repo.anySyncing,
      Object.hashAllUnordered(repo.connectedIds),
      Object.hashAll([
        for (final e in repo.syncState.entries)
          Object.hash(e.key, e.value.chats, e.value.syncing),
      ]),
    );
  }

  int _lastRepoSig = 0;
  Timer? _repoTimer;
  bool _repoDirty = false;

  /// Repository events arrive in bursts (a sync lands hundreds of chat events): the first redraws
  /// at once, the rest are folded into one redraw per [_repoWindow].
  static const _repoWindow = Duration(milliseconds: 150);

  void _messengersChanged() {
    if (!mounted) return;
    if (_repoTimer != null) {
      _repoDirty = true;
      return;
    }
    final sig = _repoSig();
    if (sig == _lastRepoSig) return;
    _lastRepoSig = sig;
    setState(() {});
    _repoTimer = Timer(_repoWindow, () {
      _repoTimer = null;
      if (_repoDirty && mounted) {
        _repoDirty = false;
        _messengersChanged();
      }
    });
  }

  /// The search text the list is filtered by: [_search] a moment after typing stops.
  String _query = '';
  Timer? _queryTimer;

  void _searchChanged() {
    _queryTimer?.cancel();
    _queryTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      final next = _search.text.trim().toLowerCase();
      if (next != _query) setState(() => _query = next);
    });
    // The clear button follows every keystroke; the list itself waits.
    setState(() {});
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

  /// The lists of the last visit (offline cache), shown before the node answers. Only while nothing live has
  /// arrived: a cached list never replaces a fresh one.
  Future<void> _showCached() async {
    try {
      final results = await Future.wait<Object>([
        _service.fromCache(() => _service.fetchChats()),
        _service
            .fromCache(() => _service.fetchProjectChats())
            .catchError((_) => const <ChatSummary>[]),
        _service
            .fromCache(() => _service.fetchBots(limit: 200))
            .catchError((_) => const <Bot>[]),
      ]);
      if (!mounted || !_loading) return;
      final agents = <String, Bot>{};
      for (final bot in results[2] as List<Bot>) {
        if (!bot.isAgent) continue;
        if (bot.id.isNotEmpty) agents[bot.id] = bot;
        if (bot.accountId.isNotEmpty) agents[bot.accountId] = bot;
      }
      setState(() {
        _nativeGen++;
        _native = [
          ...(results[0] as List<ChatSummary>),
          ...(results[1] as List<ChatSummary>),
        ];
        _agents = agents;
        _loading = false;
      });
    } catch (_) {
      // Nothing cached yet: the list waits for the node as before.
    }
  }

  /// A read that is asked for while another is running (a pin or mute just made) runs once more after it, so the change
  /// is never left waiting for the next poll.
  bool _loadAgain = false;

  Future<void> _load({bool force = false}) async {
    if (_refreshing) {
      if (force) _loadAgain = true;
      return;
    }
    _refreshing = true;
    try {
      // Expo: Personal = users.dm_threads (minus saved); Rooms = spaces.space_list.
      final results = await Future.wait<Object>([
        _service.fetchChats(),
        _service.fetchProjectChats(),
        _service.fetchBots(limit: 200).catchError((_) => const <Bot>[]),
        _service.notifyPrefs().then<Object>((p) => p).catchError((_) => const <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final bots = results[2] as List<Bot>;
      final agents = <String, Bot>{};
      for (final bot in bots) {
        if (!bot.isAgent) continue;
        if (bot.id.isNotEmpty) agents[bot.id] = bot;
        if (bot.accountId.isNotEmpty) agents[bot.accountId] = bot;
      }
      // What the person muted is kept apart from the chats (users.notify_prefs): rooms by their id, direct chats by the
      // other account's id.
      final prefs = results[3] as Map;
      final mutedSpaces = {for (final id in (prefs['muted_spaces'] as List? ?? const [])) '$id'};
      final mutedPeers = {for (final id in (prefs['muted_peers'] as List? ?? const [])) '$id'};
      final fresh = [
        for (final c in [
          ...(results[0] as List<ChatSummary>),
          ...(results[1] as List<ChatSummary>),
        ])
          (c.direct ? mutedPeers.contains(c.peer?.id ?? '') : mutedSpaces.contains(c.spaceId))
              ? c.copyWith(muted: true)
              : c,
      ];
      final sig = Object.hash(
        Object.hashAll(fresh.map((c) => c.signature)),
        Object.hashAll(agents.keys),
      );
      // Same answer as the last poll: nothing to redraw.
      if (sig != _nativeSig || _loading || _error != null) {
        _nativeSig = sig;
        setState(() {
          _nativeGen++;
          _native = fresh;
          _agents = agents;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // Keep showing what loaded before; only an empty list shows the error.
        if (_native.isEmpty) _error = '$e';
      });
    } finally {
      _refreshing = false;
    }
    if (_loadAgain && mounted) {
      _loadAgain = false;
      unawaited(_load());
    }
    unawaited(widget.dependencies.messengers?.refreshChats());
    try {
      final requests = await _service.fetchPendingRequests();
      if (mounted && requests.length != _requests) {
        setState(() => _requests = requests.length);
      }
    } catch (_) {}
  }

  Future<void> _open(ChatSummary chat) async {
    // A messenger chat opens the way a direct chat does: in the pane beside the list where there
    // is one, else as its own full page above the tabs (never inside the Chats tab) or, in the
    // floating messenger on a wide screen, as the panel. It is never a project room.
    if (chat.isBridged) {
      final pick = widget.onSelect;
      if (pick != null) {
        pick(chat);
      } else {
        await showChat(context, widget.dependencies, chat);
      }
      return;
    }
    final select = widget.onSelect;
    if (select != null) {
      select(chat);
      return;
    }
    // A project's room, from the home chats list, opens that room in its
    // workspace. Direct chats, and rooms in the floating messenger, open here.
    final openRoom = widget.onOpenSpaceRoom;
    if (!chat.direct &&
        openRoom != null &&
        (chat.spaceId.isNotEmpty || chat.spaceName.isNotEmpty)) {
      openRoom(chat.spaceId, chat.spaceName, chat.roomName, chat.roomId);
      return;
    }
    await showChat(context, widget.dependencies, chat);
    if (mounted) unawaited(_load());
  }

  void _toggleSpace(String spaceId) {
    setState(() {
      if (!_openSpaces.add(spaceId)) _openSpaces.remove(spaceId);
    });
  }

  // Long-pressing a chat pins or unpins it (and deletes a direct chat for
  // the caller).
  Future<void> _chatMenu(
    ChatSummary chat, {
    Offset? at,
    BuildContext? anchor,
  }) async {
    final repo = widget.dependencies.messengers;
    final picked = await showAppPicker<String>(
      context: context,
      anchor: anchor,
      anchorPoint: at,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                chat.pinned ? AppIcons.pinFilled : AppIcons.pin,
              ),
              title: Text(
                chat.pinned ? context.l10n.unpin : context.l10n.pinToTop,
              ),
              onTap: () => Navigator.pop(context, 'pin'),
            ),
            ListTile(
              leading: Icon(
                chat.muted
                    ? AppIcons.bellRing
                    : AppIcons.bellOff,
              ),
              title: Text(
                chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat,
              ),
              onTap: () => Navigator.pop(context, 'mute'),
            ),
            if (chat.isBridged)
              ListTile(
                leading: const Icon(AppIcons.messageSquareCheck),
                title: Text(context.l10n.markAsRead),
                onTap: () => Navigator.pop(context, 'read'),
              ),
            if (chat.direct && !chat.isBridged)
              ListTile(
                leading: const Icon(AppIcons.trash2),
                title: Text(context.l10n.deleteChatForMe),
                onTap: () => Navigator.pop(context, 'clear'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    try {
      if (chat.isBridged) {
        // The node keeps the choice; the repository shows it at once and takes it back if the node refuses.
        if (picked == 'pin') await repo?.setChatPrefs(chat.roomId, pinned: !chat.pinned);
        if (picked == 'mute') await repo?.setChatPrefs(chat.roomId, muted: !chat.muted);
        if (picked == 'read') await repo?.markRead(chat.roomId);
        return;
      }
      if (picked == 'pin') {
        _patchNative(chat, pinned: !chat.pinned);
        if (chat.direct) {
          final peer = chat.peer?.id ?? chat.roomId;
          await _service.pinChat(peer, !chat.pinned);
        } else {
          await _service.pinProject(chat.spaceId, !chat.pinned);
        }
      } else if (picked == 'mute') {
        _patchNative(chat, muted: !chat.muted);
        final peer = chat.peer?.id ?? chat.roomId;
        await _service.notifyMute(
          space: chat.direct ? '' : chat.spaceId,
          peer: chat.direct ? peer : '',
          muted: !chat.muted,
        );
      } else {
        final peer = chat.peer?.id ?? chat.roomId;
        await _service.clearChat(peer);
      }
      await _load(force: true);
    } catch (e) {
      if (!mounted) return;
      // The row goes back to what the server has.
      unawaited(_load(force: true));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotChangeIt(e))));
    }
  }

  /// Shows a pin or mute on Decillion's own chat at once (the server is asked next); [_load] puts the server's answer back.
  void _patchNative(ChatSummary chat, {bool? pinned, bool? muted}) {
    if (!mounted) return;
    setState(() {
      _nativeGen++;
      _nativeSig = 0;
      _native = [
        for (final c in _native)
          if (c.key != chat.key)
            c
          else if (pinned == null)
            c.copyWith(muted: muted)
          else
            (pinned ? c.copyWith(pinnedAt: DateTime.now(), muted: muted) : c.copyWith(clearPin: true, muted: muted)),
      ];
    });
  }

  Future<void> _newChat() async {
    final picked = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => _NewChatPage(dependencies: widget.dependencies),
      ),
    );
    if (picked == null || !mounted) return;
    // Someone on a connected messenger: the same list, a different way to start the chat.
    if (picked is NewChatPick) {
      final chat = await startNetworkChat(context, widget.dependencies, picked);
      if (chat != null && mounted) await _open(chat);
      return;
    }
    final peer = picked as String;
    try {
      final chat = await _service.openDirect(peer);
      if (!mounted) return;
      await _open(chat);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotStartChat(e))),
      );
    }
  }

  /// Makes the room the new-room-or-group page asked for, and opens it.
  /// The page closes first, so the room opens over the list and not over the form.
  Future<bool> _newSpaceNamed(
    String name,
    void Function(Workspace) made,
  ) async {
    try {
      made(await widget.dependencies.service.createSpace(name, ''));
      return true;
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.createFailed(e))));
      return false;
    }
  }

  Future<void> _openCreatedSpace(Workspace created) async {
    // Prefer id so the desk loads this project, not a name collision / home.
    final openRoom = widget.onOpenSpaceRoom;
    if (openRoom != null && created.id.isNotEmpty) {
      openRoom(created.id, created.name, '', '');
      return;
    }
    final open = widget.onOpenWorkspace;
    if (open != null) {
      open(created.name);
      return;
    }
    await _load();
  }

  Future<void> _composeMenu(BuildContext fabContext) async {
    final box = fabContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final overlay = Overlay.of(fabContext).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(
      box.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final picked = await showAppMenu<String>(
      context: fabContext,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'space',
          child: ListTile(
            dense: true,
            leading: const Icon(AppIcons.userRoundPlus),
            title: Text(context.l10n.newRoomOrGroup),
          ),
        ),
        PopupMenuItem(
          value: 'chat',
          child: ListTile(
            dense: true,
            leading: const Icon(AppIcons.compose),
            title: Text(context.l10n.newChat),
          ),
        ),
      ],
    );
    if (!mounted || picked == null) return;
    if (picked == 'space') {
      // One page for both: Decillion room first, then a group on each connected messenger that can make them.
      Workspace? room;
      // Without messengers there is nothing to choose: the room is made as before.
      if (widget.dependencies.messengers == null ||
          widget.dependencies.messengerApi == null) {
        room = await promptCreateWorkspace(context, widget.dependencies);
        if (room != null && mounted) await _openCreatedSpace(room);
        return;
      }
      final chat = await promptNewGroup(
        context,
        widget.dependencies,
        onCreateSpace: (name) => _newSpaceNamed(name, (w) => room = w),
      );
      if (!mounted) return;
      if (room != null) {
        await _openCreatedSpace(room!);
      } else if (chat != null) {
        await _open(chat);
      }
    } else if (picked == 'chat') {
      await _newChat();
    }
  }

  /// Everything the list derives from its inputs (chats, filter, badge, search), computed once per
  /// change of those inputs instead of several times per build.
  _Derived? _derived;
  int _dNative = -1;
  List<BridgedChat>? _dBridged;
  bool _dAccounts = false;
  int _dConnected = 0;
  _Filter? _dFilter;
  String? _dNetwork;
  String _dQuery = '';

  _Derived get _d {
    final repo = widget.dependencies.messengers;
    final bridged = (repo == null || repo.available != true)
        ? null
        : repo.chats;
    final accounts = repo?.hasAccounts ?? false;
    final connected = _connectedIds;
    final connectedHash = connected == null
        ? -1
        : Object.hashAllUnordered(connected);
    final cached = _derived;
    if (cached != null &&
        _dNative == _nativeGen &&
        identical(_dBridged, bridged) &&
        _dAccounts == accounts &&
        _dConnected == connectedHash &&
        _dFilter == _filter &&
        _dNetwork == _network &&
        _dQuery == _query) {
      return cached;
    }
    var fresh = _derive(bridged, accounts, connected);
    // A tab with no chat left is gone from the bar: the list falls back to All.
    if (_filter != _Filter.all && (fresh.counts[_filter] ?? 0) == 0) {
      _filter = _Filter.all;
      fresh = _derive(bridged, accounts, connected);
    }
    _derived = fresh;
    _dNative = _nativeGen;
    _dBridged = bridged;
    _dAccounts = accounts;
    _dConnected = connectedHash;
    _dFilter = _filter;
    _dNetwork = _network;
    _dQuery = _query;
    // Rows of chats that left the list are not kept.
    final live = {for (final e in fresh.shown) e.cacheKey};
    _rows.removeWhere((key, _) => !live.contains(key));
    return fresh;
  }

  _Derived _derive(
    List<BridgedChat>? bridged,
    bool accounts,
    Set<String>? connected,
  ) {
    final chats = <ChatSummary>[
      ..._native,
      if (bridged != null)
        for (final c in bridged) _summaryOf(c),
    ];
    final hasMessengers = (bridged != null && bridged.isNotEmpty) || accounts;
    final q = _query;

    var unreadAll = 0, unreadPersonal = 0, unreadRooms = 0;
    final counts = {for (final f in _Filter.values) f: 0};
    final countedSpaces = {for (final f in _Filter.values) f: <String>{}};
    final directs = <_DirectEntry>[];
    final rooms = <_SpaceEntry>[];
    final roomsBySpace = <String, _SpaceEntry>{};
    for (final chat in chats) {
      unreadAll += chat.unread;
      if (_inFilter(_Filter.personal, chat)) unreadPersonal += chat.unread;
      if (_inFilter(_Filter.rooms, chat)) unreadRooms += chat.unread;
      if (chat.isBuddy || chat.home) continue;
      for (final f in _Filter.values) {
        if (!_inFilter(f, chat)) continue;
        if (chat.direct || countedSpaces[f]!.add(chat.spaceId))
          counts[f] = counts[f]! + 1;
      }
      if (!_inFilter(_filter, chat)) continue;
      if (!_inNetwork(chat)) continue;
      if (chat.direct) {
        if (_chatMatches(chat, q)) directs.add(_DirectEntry(chat));
        continue;
      }
      if (!_chatMatches(chat, q) &&
          !(q.isEmpty || chat.spaceName.toLowerCase().contains(q)))
        continue;
      final existing = roomsBySpace[chat.spaceId];
      if (existing == null) {
        final entry = _SpaceEntry(chat.spaceId)..rooms.add(chat);
        roomsBySpace[chat.spaceId] = entry;
        rooms.add(entry);
      } else {
        existing.rooms.add(chat);
      }
    }
    final entries = <_ChatEntry>[...directs, ...rooms]..sort(_newerFirst);
    return _Derived(
      chats: chats,
      shown: entries,
      unreadAll: unreadAll,
      unreadPersonal: unreadPersonal,
      unreadRooms: unreadRooms,
      counts: counts,
      badges: networkBadgesOf(chats, connected: connected),
      hasMessengers: hasMessengers,
      noChatItems: !chats.any((c) => !c.isBuddy && !c.home),
    );
  }

  bool _inNetwork(ChatSummary chat) {
    final n = _network;
    if (n == null) return true;
    return n == decillionNetwork
        ? !chat.isBridged
        : chat.isBridged && canonicalNetwork(chat.network) == n;
  }

  /// Ids of the networks with a login, or null while that is not known.
  Set<String>? get _connectedIds {
    final repo = widget.dependencies.messengers;
    if (repo == null || repo.available != true) return null;
    return repo.connectedIds;
  }

  /// The messengers to pick one of, under the Messengers tab once there are two.
  Widget? _networkFilter() {
    final badges = [
      for (final b in _d.badges)
        if (b.id != decillionNetwork) b,
    ];
    final shown = _filter == _Filter.messengers && badges.length > 1;
    // A messenger that has gone (disconnected, or its chats left) cannot stay
    // picked, and neither can one behind another tab.
    if (_network != null &&
        (!shown || !badges.any((b) => b.id == _network))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _network != null) setState(() => _network = null);
      });
    }
    if (!shown) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ChoiceChips(
        key: const ValueKey('network-badges'),
        labels: [context.l10n.all, for (final b in badges) b.name],
        selected: badges.indexWhere((b) => b.id == _network) + 1,
        onSelected: (i) =>
            setState(() => _network = i == 0 ? null : badges[i - 1].id),
      ),
    );
  }

  /// Whether a chat belongs under a filter. Messengers is the one filter that
  /// follows where a chat lives; the others follow what it is, whichever it is on.
  bool _inFilter(_Filter f, ChatSummary chat) {
    switch (f) {
      case _Filter.all:
        return true;
      case _Filter.personal:
        return chat.direct && !chat.isBridged;
      case _Filter.rooms:
        return !chat.direct && !chat.isBridged;
      case _Filter.messengers:
        return chat.isBridged;
    }
  }

  /// The lower-cased text a search looks in, built once per chat object.
  final Expando<String> _haystacks = Expando<String>('chat search text');

  bool _chatMatches(ChatSummary chat, String q) {
    if (q.isEmpty) return true;
    final hay = _haystacks[chat] ??=
        '${chat.title} ${chat.spaceName} ${chat.roomName} '
                '${chat.peer?.handle ?? ''} ${chat.lastBody}'
            .toLowerCase();
    return hay.contains(q);
  }

  int _newerFirst(_ChatEntry a, _ChatEntry b) {
    final ap = a.pinnedAt;
    final bp = b.pinnedAt;
    if ((ap != null) != (bp != null)) return ap == null ? 1 : -1;
    if (ap != null && bp != null) {
      final byPin = bp.compareTo(ap);
      if (byPin != 0) return byPin;
    }
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final au = a.updatedAt ?? epoch;
    final bu = b.updatedAt ?? epoch;
    return bu.compareTo(au);
  }

  /// How many list rows each filter shows (a project counts once).
  int _count(_Filter f) => _d.counts[f] ?? 0;

  /// Built rows, kept while what they show is unchanged: a rebuild of the list hands the same
  /// widget instance back, and Flutter then skips that row entirely.
  final _rows = <String, ({Object sig, Widget widget})>{};

  Widget _rowFor(_ChatEntry entry, bool dense, {bool grouped = false}) {
    final Object sig;
    if (entry is _DirectEntry) {
      final agent = _agentFor(entry.chat);
      sig = (
        entry.chat.signature,
        _me,
        dense,
        grouped,
        agent == null
            ? 0
            : Object.hash(
                agent.id,
                agent.name,
                agent.avatar,
                agent.accountId,
                agent.status,
                agent.vmType,
                agent.ownerId,
              ),
      );
    } else {
      final space = entry as _SpaceEntry;
      sig = (
        Object.hashAll([for (final r in space.rooms) r.signature]),
        _me,
        dense,
        grouped,
        _openSpaces.contains(space.spaceId),
        _nativeGen,
        Theme.of(context).colorScheme.primary,
        AppShape.innerOf(context),
      );
    }
    final key = entry.cacheKey;
    final hit = _rows[key];
    if (hit != null && hit.sig == sig) return hit.widget;
    final built = KeyedSubtree(
      key: ValueKey(key),
      child: _entryTile(entry, dense, grouped: grouped),
    );
    _rows[key] = (sig: sig, widget: built);
    return built;
  }

  /// Placeholder for a list that is loading, failed, or empty. [expand] fills
  /// the rail under a fixed header; otherwise the block sits in the page scroll.
  Widget _listPlaceholder(List<_ChatEntry> shown, {required bool expand}) {
    if (_loading) {
      if (expand) return const SkeletonList();
      return Column(
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            const SkeletonListTile(),
          ],
        ],
      );
    }
    final Widget message;
    if (_error != null) {
      message = NothingHere(
        icon: AppIcons.warning,
        title: context.l10n.couldNotLoadChats,
        text: _error!,
      );
    } else {
      final rooms = _filter == _Filter.rooms;
      message = NothingHere(
        icon: _query.isNotEmpty ? AppIcons.search : AppIcons.chat,
        title: _query.isNotEmpty
            ? context.l10n.noMatchingChats
            : rooms
            ? context.l10n.noRoomsYet2
            : context.l10n.noChatsYet,
        text: _query.isNotEmpty
            ? ''
            : rooms
            ? context.l10n.projectsYouBelongToShowUp
            : context.l10n.startOneWithAPersonOr,
      );
    }
    return expand
        ? Center(child: SingleChildScrollView(child: message))
        : message;
  }

  /// A slim line under the header while a connected messenger's chats are still being read in:
  /// "Syncing WhatsApp · 34 chats". Gone as soon as every list has settled.
  Widget? _syncNotice() {
    final repo = widget.dependencies.messengers;
    if (repo == null || repo.available != true || !repo.anySyncing) return null;
    final names = <String>[];
    var chats = 0;
    for (final p in repo.connectedPlatforms) {
      if (!repo.isSyncing(p.id)) continue;
      names.add(p.name);
      chats += repo.syncState[p.id]?.chats ?? 0;
    }
    if (names.isEmpty) return null;
    final label = chats <= 0
        ? context.l10n.syncingNamesNoCount(names.join(', '))
        : chats == 1
        ? context.l10n.syncingNamesOneChat(names.join(', '))
        : context.l10n.syncingNamesChats(
            names.join(', '),
            localDigits(context, '$chats'),
          );
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('messenger-sync-notice'),
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context),
            ),
          ),
        ],
      ),
    );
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
    final chrome = _MessengerChrome(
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
        for (final f in filters) f == _Filter.all ? d.unreadAll : 0,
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
              child: _ChatGroup(
                children: [
                  for (final e in shown.take(_glassWindow))
                    _rowFor(e, dense, grouped: true),
                ],
              ),
            )
          : DecoratedSliver(
              decoration: _groupCardDecoration(context),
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
                      if (networks != null)
                        SliverToBoxAdapter(child: networks),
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
                      child: ListView.builder(
                        padding: EdgeInsets.only(bottom: listBottom),
                        itemCount: shown.length,
                        itemBuilder: (context, i) => _rowFor(shown[i], dense),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// How many rows a glass-pack card holds so far.
  int _glassWindow = 60;

  Widget _entryTile(_ChatEntry entry, bool dense, {bool grouped = false}) {
    if (entry is _DirectEntry) {
      final chat = entry.chat;
      return _ChatTile(
        chat: chat,
        me: _me,
        agent: _agentFor(chat),
        dense: dense,
        grouped: grouped,
        onTap: () => _open(chat),
        onMenu: (at, anchor) => _chatMenu(chat, at: at, anchor: anchor),
      );
    }
    final space = entry as _SpaceEntry;
    final open = _openSpaces.contains(space.spaceId);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.palette.ask.withValues(alpha: open ? .6 : 0),
        borderRadius: grouped
            ? BorderRadius.zero
            : BorderRadius.circular(AppShape.innerOf(context)),
      ),
      child: Column(
        children: [
          _SpaceChatTile(
            space: space,
            me: _me,
            dense: dense,
            expanded: open,
            onToggle: () => _toggleSpace(space.spaceId),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? _SpaceRooms(
                    rooms: space.orderedRooms,
                    me: _me,
                    dense: dense,
                    onOpen: _open,
                    onMenu: (chat, at, anchor) =>
                        _chatMenu(chat, at: at, anchor: anchor),
                    agentOf: _agentFor,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// A direct chat, or one project folded down to a single list row.
abstract class _ChatEntry {
  DateTime? get pinnedAt;
  DateTime? get updatedAt;

  /// Names this row across rebuilds (its widget key, and its place in the row cache).
  String get cacheKey;
}

/// What the list shows, worked out once per change of its inputs.
class _Derived {
  const _Derived({
    required this.chats,
    required this.shown,
    required this.unreadAll,
    required this.unreadPersonal,
    required this.unreadRooms,
    required this.counts,
    required this.badges,
    required this.hasMessengers,
    required this.noChatItems,
  });

  final List<ChatSummary> chats;
  final List<_ChatEntry> shown;
  final int unreadAll;
  final int unreadPersonal;
  final int unreadRooms;
  final Map<_Filter, int> counts;
  final List<NetworkBadge> badges;
  final bool hasMessengers;

  /// No chat of any kind (the Buddy home chat aside): no direct chat, no space, no messenger room.
  final bool noChatItems;
}

class _DirectEntry extends _ChatEntry {
  _DirectEntry(this.chat);
  final ChatSummary chat;

  @override
  String get cacheKey => chat.key;
  @override
  DateTime? get pinnedAt => chat.pinnedAt;
  @override
  DateTime? get updatedAt => chat.updatedAt;
}

class _SpaceEntry extends _ChatEntry {
  _SpaceEntry(this.spaceId);
  final String spaceId;
  final List<ChatSummary> rooms = [];

  String get name {
    for (final room in rooms) {
      if (room.spaceName.isNotEmpty) return room.spaceName;
    }
    return appL10n.space;
  }

  @override
  String get cacheKey => 'space:$spaceId';

  int get unread => rooms.fold(0, (sum, room) => sum + room.unread);
  bool get working => rooms.any((room) => room.working);
  bool get typing => rooms.any((room) => room.typing);

  @override
  DateTime? get pinnedAt {
    DateTime? best;
    for (final room in rooms) {
      final pinned = room.pinnedAt;
      if (pinned != null && (best == null || pinned.isAfter(best))) {
        best = pinned;
      }
    }
    return best;
  }

  @override
  DateTime? get updatedAt {
    DateTime? best;
    for (final room in rooms) {
      final at = room.updatedAt;
      if (at != null && (best == null || at.isAfter(best))) best = at;
    }
    return best;
  }

  /// The room whose latest message represents the space while it is folded.
  ChatSummary get latest {
    var best = rooms.first;
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    var bestAt = best.updatedAt ?? epoch;
    for (final room in rooms.skip(1)) {
      final at = room.updatedAt ?? epoch;
      if (at.isAfter(bestAt)) {
        best = room;
        bestAt = at;
      }
    }
    return best;
  }

  /// Pinned rooms first, then the ones that spoke most recently.
  List<ChatSummary> get orderedRooms {
    final copy = [...rooms];
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch);
    });
    return copy;
  }
}

/// One project in the chat list. Tap, long-press, or right-click spreads its
/// rooms underneath, the way a Telegram forum shows its topics in the list.
class _SpaceChatTile extends StatelessWidget {
  const _SpaceChatTile({
    required this.space,
    required this.me,
    required this.expanded,
    required this.onToggle,
    this.dense = false,
  });

  final _SpaceEntry space;
  final String me;
  final bool dense;
  final bool expanded;
  final VoidCallback onToggle;

  String get _preview {
    final latest = space.latest;
    final room = latest.roomName.isEmpty ? appL10n.room2 : latest.roomName;
    final preview = _chatPreview(latest, me);
    return preview.isEmpty ? room : '$room · $preview';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => onToggle(),
      onSecondaryTapDown: (_) => onToggle(),
      child: AppRow(
        onTap: onToggle,
        title: space.name,
        leading: ChatAvatar(
          chat: space.latest,
          radius: AppMetrics.avatar / 2,
          asSpace: true,
        ),
        mark: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ThemeChrome.isKashi(context))
              _TypeTag(
                space.rooms.length > 1
                    ? context.l10n.roomsTag(space.rooms.length)
                    : context.l10n.data('ROOM'),
              ),
            Semantics(
              label: expanded
                  ? context.l10n.hideRooms
                  : context.l10n.showRooms,
              child: AnimatedRotation(
                duration: const Duration(milliseconds: 220),
                turns: expanded ? .5 : 0,
                child: Icon(
                  AppIcons.chevronDown,
                  size: 16,
                  color: context.palette.muted,
                ),
              ),
            ),
          ],
        ),
        subtitle: _Status(
          text: _preview,
          working: space.working,
          typing: space.typing,
        ),
        end: RowEnd(
          time: whenOf(context, space.updatedAt),
          count: space.unread,
          marks: _RowMarks(pinned: space.pinnedAt != null),
        ),
      ),
    );
  }
}

/// The line under a chat's name: what goes on in it now, or its last message.
class _Status extends StatelessWidget {
  const _Status({
    required this.text,
    required this.working,
    required this.typing,
  });
  final String text;
  final bool working, typing;

  @override
  Widget build(BuildContext context) {
    final style = AppRow.subtitleStyle(context);
    if (working || typing) {
      return Text(
        working
            ? exploreText(context, 'Working…', 'در حال کار…')
            : context.l10n.typing2,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: context.palette.accentText),
      );
    }
    return Text(
      text,
      // An English message is cut at its own end, not at its start.
      textDirection: scriptDirectionOf(text),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// What stands before a chat's time: muted, pinned.
class _RowMarks extends StatelessWidget {
  const _RowMarks({this.muted = false, this.pinned = false});
  final bool muted, pinned;

  @override
  Widget build(BuildContext context) {
    Widget mark(IconData icon, String label) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Semantics(
        label: label,
        child: Icon(icon, size: 14, color: context.palette.muted),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (muted) mark(AppIcons.bellOff, exploreText(context, 'Muted', 'بی‌صدا')),
        if (pinned) mark(AppIcons.pin, context.l10n.pinned),
      ],
    );
  }
}

/// The rooms of an expanded space, drawn under it like forum topics.
class _SpaceRooms extends StatelessWidget {
  const _SpaceRooms({
    required this.rooms,
    required this.me,
    required this.dense,
    required this.onOpen,
    required this.onMenu,
    this.agentOf,
  });

  final List<ChatSummary> rooms;
  final String me;
  final bool dense;
  final Bot? Function(ChatSummary chat)? agentOf;
  final ValueChanged<ChatSummary> onOpen;
  final void Function(ChatSummary chat, Offset at, BuildContext anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 34, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: context.palette.outline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
          child: Column(
            children: [
              for (final room in rooms)
                _ChatTile(
                  chat: room,
                  me: me,
                  agent: agentOf?.call(room),
                  dense: dense,
                  topic: true,
                  onTap: () => onOpen(room),
                  onMenu: (at, anchor) => onMenu(room, at, anchor),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many chat rows have been built (debug builds only), so a test can tell that one chat's
/// update rebuilt one row and not the list.
@visibleForTesting
int debugChatTileBuilds = 0;

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    required this.chat,
    required this.me,
    required this.onTap,
    required this.onMenu,
    this.agent,
    this.dense = false,
    this.topic = false,
    this.grouped = false,
  });

  final ChatSummary chat;
  final String me;
  final Bot? agent;
  final bool dense;

  /// Drawn inside a [_ChatGroup] card: no unread wash, the badge and time
  /// carry it.
  final bool grouped;

  /// A room shown under its space, rather than as its own chat.
  final bool topic;
  final VoidCallback onTap;
  final void Function(Offset at, BuildContext anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    assert(() {
      debugChatTileBuilds++;
      return true;
    }());
    final size = topic ? 36.0 : AppMetrics.avatar;
    final agentRow =
        chat.direct && !chat.isBuddy && (chat.peer?.isAgent ?? false);
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onLongPressStart: (d) => onMenu(d.globalPosition, context),
      onSecondaryTapDown: (d) => onMenu(d.globalPosition, context),
      child: AppRow(
        onTap: onTap,
        title: chat.title,
        minHeight: topic ? 56 : AppMetrics.row,
        leading: WithNetwork(
          network: chat.isBridged ? chat.network : '',
          size: size,
          child: ChatAvatar(chat: chat, radius: size / 2, agent: agent),
        ),
        mark: chat.blocked
            ? Semantics(
                label: context.l10n.blocked,
                child: Icon(
                  AppIcons.blocked,
                  size: 14,
                  color: context.palette.muted,
                ),
              )
            : agentRow && ThemeChrome.isKashi(context)
            ? const _TypeTag('AGENT')
            : null,
        subtitle: _Status(
          text: _chatPreview(chat, me),
          working: chat.working,
          typing: chat.typing,
        ),
        end: RowEnd(
          time: whenOf(context, chat.updatedAt),
          count: chat.unread,
          marks: _RowMarks(muted: chat.muted, pinned: chat.pinned),
        ),
      ),
    );
  }
}

String _chatPreview(ChatSummary chat, String me) {
  // markupPreview is already fail-soft; keep a local catch so a future
  // regression cannot grey-box the whole chats list (ErrorWidget in a
  // ListView expands into the blank panel under the chrome).
  String body;
  try {
    body = markupPreview(chat.lastBody);
  } catch (_) {
    body = chat.lastBody.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (body.length > 160) body = '${body.substring(0, 160)}…';
  }
  final text = body.isNotEmpty
      ? body
      : chat.lastAttachments > 0
      ? (chat.lastAttachments == 1 || !appL10n.localeName.startsWith('fa')
            ? '📎 ${chat.lastAttachments == 1 ? appL10n.attachment : '${chat.lastAttachments} attachments'}'
            : '📎 ${persianDigits('${chat.lastAttachments}')} پیوست')
      : '';
  if (text.isEmpty) {
    if (chat.isBuddy) return appL10n.notesVoice;
    return chat.direct ? appL10n.sayHello : appL10n.noMessagesYet;
  }
  // Kept apart, so the name and the words each read in their own direction.
  if (chat.lastSenderId == me) return appL10n.youColonText(isolated(text));
  if (!chat.direct && chat.lastSenderName.isNotEmpty) {
    return '${isolated(chat.lastSenderName)}: ${isolated(text)}';
  }
  return text;
}

/// Kashi kind label (AGENT, ROOM): neutral mono caps on a sunken pill.
class _TypeTag extends StatelessWidget {
  const _TypeTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        context.l10n.data(text),
        style: ThemeChrome.numeric(context).copyWith(
          fontSize: 9.5,
          letterSpacing: .8,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The top of the chats: the title with its buttons, the search field, the
/// tabs, and the questions that wait for an answer.
class _MessengerChrome extends StatelessWidget {
  const _MessengerChrome({
    required this.title,
    required this.search,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.filterIndex,
    required this.onFilter,
    required this.onCompose,
    required this.filterNames,
    required this.filterCounts,
    this.bell,
    this.onClose,
    this.requests = 0,
    this.onRequests,
    this.onConnect,
    this.bare = false,
  });

  /// Only the title: no search, filters or requests (the list below is not a list yet).
  final bool bare;

  /// Opens the messenger connection settings (a button by the compose one).
  final VoidCallback? onConnect;
  final Widget? bell;

  /// Filter names, with the number each one shows (0: none).
  final List<String> filterNames;
  final List<int> filterCounts;

  final String title;
  final TextEditingController search;
  final VoidCallback onSearchChanged;
  final VoidCallback onClearSearch;
  final int filterIndex;
  final ValueChanged<int> onFilter;
  final Future<void> Function(BuildContext fabContext) onCompose;
  final VoidCallback? onClose;
  final int requests;
  final VoidCallback? onRequests;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTop(
          title: title,
          actions: [
            if (onConnect != null)
              RoundAction(
                key: const ValueKey('connect-messengers'),
                icon: AppIcons.hub,
                tooltip: appL10n.data('Connect messengers'),
                onPressed: onConnect,
              ),
            ?bell,
            Builder(
              builder: (buttonContext) => RoundAction(
                icon: AppIcons.compose,
                tooltip: context.l10n.newLabel2,
                primary: true,
                onPressed: () => onCompose(buttonContext),
              ),
            ),
            if (onClose != null)
              RoundAction(
                icon: AppIcons.close,
                tooltip: context.l10n.close,
                onPressed: onClose,
              ),
          ],
        ),
        if (!bare) ...[
          SoftSearchField(
            controller: search,
            hintText: context.l10n.searchChats,
            onChanged: (_) => onSearchChanged(),
            trailing: search.text.isEmpty
                ? null
                : RoundAction(
                    icon: AppIcons.close,
                    iconSize: 20,
                    tooltip: context.l10n.clear,
                    onPressed: onClearSearch,
                  ),
          ),
          // A bar of only All says nothing: it shows once a second kind of chat exists.
          if (filterNames.length > 1) ...[
            // The bar has 4 of its own above and below.
            const SizedBox(height: 4),
            SegmentedTabBar(
              key: const ValueKey('chat-filters'),
              labels: filterNames,
              counts: filterCounts,
              selectedIndex: filterIndex,
              onTap: onFilter,
            ),
          ],
          if (requests > 0 && onRequests != null) ...[
            const SizedBox(height: 12),
            ListCard(
              children: [
                AppRow(
                  onTap: onRequests,
                  leading: const IconTile(AppIcons.warning, warning: true),
                  title: requests == 1
                      ? context.l10n.n1QuestionIsWaiting
                      : context.l10n.questionsAreWaiting(requests),
                  subtitle: Text(
                    context.l10n.tapToAnswer,
                    style: AppRow.subtitleStyle(context),
                  ),
                  end: const RowArrow(),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// Picks who to start a direct chat with: a person or agent found by @handle,
/// or one of the account's own agents. Pops with the chosen account id.
class _NewChatPage extends StatefulWidget {
  const _NewChatPage({required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<_NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<_NewChatPage> {
  final _query = TextEditingController();
  List<AccountSummary> _results = const [];
  List<Bot> _foundAgents = const [];
  List<Bot> _agents = const [];
  // People of the connected messengers who match, with the network each is on.
  List<({MessengerPlatform platform, PersonRef who})> _network = const [];
  Timer? _debounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    widget.dependencies.service
        .fetchBots()
        .then((bots) {
          if (mounted)
            setState(
              () => _agents = bots
                  .where((b) => b.isAgent && !b.isBuiltin)
                  .toList(),
            );
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final q = text.trim().replaceFirst(RegExp(r'^@+'), '');
      if (q.isEmpty) {
        if (mounted) {
          setState(() {
            _results = const [];
            _foundAgents = const [];
            _network = const [];
          });
        }
        return;
      }
      setState(() => _searching = true);
      try {
        // People and agents are searched apart: users.search only ever
        // returns people, and apps are not chat partners.
        final service = widget.dependencies.service;
        final found = await service.searchUsers(q, limit: 12);
        final bots = await service
            .searchBots(q, kind: 'agent', limit: 12)
            .catchError((_) => <Map<String, dynamic>>[]);
        final me = widget.dependencies.sessionController.session?.accountId;
        final mine = {for (final b in _agents) b.id};
        final onNetworks = await _searchNetworks(q);
        if (mounted) {
          setState(() {
            _network = onNetworks;
            _results = found.where((a) => a.id != me).toList();
            _foundAgents = bots
                .map(Bot.fromJson)
                .where((b) => !b.isBuiltin && !mine.contains(b.id))
                .toList();
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _results = const [];
            _foundAgents = const [];
          });
        }
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  /// The networks the person can start a chat on.
  List<MessengerPlatform> get _networks => [
    for (final p
        in widget.dependencies.messengers?.platforms ??
            const <MessengerPlatform>[])
      if (p.startChat.supported && p.logins.isNotEmpty) p,
  ];

  Future<List<({MessengerPlatform platform, PersonRef who})>> _searchNetworks(
    String q,
  ) async {
    final api = widget.dependencies.messengerApi;
    if (api == null || q.length < 2) return const [];
    final all = await Future.wait([
      for (final p in _networks)
        api
            .searchPeople(p.id, p.logins.first.id, q)
            .then((r) => [for (final w in r.take(5)) (platform: p, who: w)])
            .catchError(
              (_) => <({MessengerPlatform platform, PersonRef who})>[],
            ),
    ]);
    return [for (final l in all) ...l];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final gutter = compact ? 16.0 : 26.0;
    final raw = _query.text.trim();
    final pastedId = RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(raw);
    final agents = raw.isEmpty
        ? _agents
        : _agents
              .where((b) => b.name.toLowerCase().contains(raw.toLowerCase()))
              .toList();
    // The chat list stays transparent so the rail's glass shows through.
    // This page slides over that list, so its fill has to be opaque or the
    // chats stay visible until people and agents arrive.
    final background = Color.alphaBlend(
      AppSurfaces.tint(scheme).withValues(alpha: AppSurfaces.tintAlpha(scheme)),
      theme.scaffoldBackgroundColor,
    );
    final topPad = compact ? 12.0 : 18.0;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(gutter, topPad, gutter, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: context.l10n.backToChats,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(AppIcons.chevronBack),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.l10n.newChat,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _query,
                autofocus: true,
                onChanged: (v) {
                  setState(() {});
                  _search(v);
                },
                decoration: InputDecoration(
                  hintText: context.l10n.searchPeopleAndAgentsByHandle,
                  prefixIcon: const Icon(AppIcons.userRoundSearch),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (pastedId)
                      _PickTile(
                        icon: AppIcons.hash,
                        title: context.l10n.account2(raw),
                        subtitle: context.l10n.startAChatWithThisAccount,
                        onTap: () => Navigator.of(context).pop(raw),
                      ),
                    for (final r in _results)
                      _PickTile(
                        icon: AppIcons.person,
                        title: '@${r.handle}',
                        avatar: r.avatar,
                        subtitle: context.l10n.person,
                        onTap: () => Navigator.of(context).pop(r.id),
                      ),
                    for (final n in _network)
                      _PickTile(
                        icon: AppIcons.chat,
                        title: n.who.label,
                        avatar:
                            widget.dependencies.messengerApi?.mediaUrlNow(
                              n.who.avatar,
                            ) ??
                            '',
                        subtitle: n.platform.name,
                        onTap: () => Navigator.of(context).pop(
                          NewChatPick(
                            n.platform,
                            n.platform.logins.first.id,
                            n.who.id,
                          ),
                        ),
                      ),
                    // What was typed can be a number or a name the network knows, though it is in nobody's list.
                    if (raw.length >= 3 && !pastedId)
                      for (final p in _networks)
                        _PickTile(
                          icon: AppIcons.send,
                          title: raw,
                          subtitle: context.l10n.data(p.name),
                          onTap: () => Navigator.of(
                            context,
                          ).pop(NewChatPick(p, p.logins.first.id, raw)),
                        ),
                    for (final b in _foundAgents)
                      _PickTile(
                        icon: AppIcons.bot,
                        title: b.name,
                        bot: b,
                        userId:
                            widget
                                .dependencies
                                .sessionController
                                .session
                                ?.accountId ??
                            '',
                        subtitle: context.l10n.agent,
                        onTap: () => Navigator.of(
                          context,
                        ).pop(b.accountId.isNotEmpty ? b.accountId : b.id),
                      ),
                    if (agents.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
                        child: Text(
                          context.l10n.yourAgents,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .8,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      for (final b in agents)
                        _PickTile(
                          icon: AppIcons.bot,
                          title: b.name,
                          bot: b,
                          userId:
                              widget
                                  .dependencies
                                  .sessionController
                                  .session
                                  ?.accountId ??
                              '',
                          subtitle: context.l10n.agent,
                          onTap: () => Navigator.of(
                            context,
                          ).pop(b.accountId.isNotEmpty ? b.accountId : b.id),
                        ),
                    ],
                    if (raw.isNotEmpty &&
                        !_searching &&
                        _results.isEmpty &&
                        _foundAgents.isEmpty &&
                        _network.isEmpty &&
                        _networks.isEmpty &&
                        !pastedId)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.l10n.nobodyFoundFor(raw),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.avatar = '',
    this.bot,
    this.userId = '',
  });
  final IconData icon;

  /// The picture shown over [icon], when there is one.
  final String avatar;

  /// When set (an agent), shows its creature, picture or initials.
  final Bot? bot;
  final String userId;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
    ),
    leading: bot != null
        ? BotAvatar(bot: bot!, radius: 20)
        : Builder(
            builder: (context) {
              const radius = 20.0;
              final size = radius * 2;
              final corners = context.avatarBorderRadius(size);
              final picture = Avatars.of(avatar);
              return HaloRing(
                borderRadius: corners,
                child: AvatarFace(
                  size: size,
                  borderRadius: corners,
                  backgroundColor: ThemeRoles.wellFill(context),
                  foregroundImage: picture,
                  onImageError: picture == null ? null : (_, __) {},
                  child: Icon(icon, color: ThemeRoles.wellInk(context)),
                ),
              );
            },
          ),
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Text(subtitle),
    onTap: onTap,
  );
}

/// The card the chat rows stand on.
BoxDecoration _groupCardDecoration(BuildContext context) =>
    context.surfaceDecoration(
      SurfaceRole.card,
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
    );

/// A chats card is many screens tall: its glass light is laid out over this
/// height, as on the app's other glass surfaces, instead of being stretched
/// over the whole card where it can't be seen.
const double _cardSheenExtent = 240;

/// The card of rows of the liquid-glass packs; every other pack uses a lazily
/// built [DecoratedSliver] instead.
class _ChatGroup extends StatelessWidget {
  const _ChatGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppShape.innerOf(context));
    final rows = Column(
      children: [
        for (final (i, row) in children.indexed) ...[
          if (i > 0) const RowLine(),
          row,
        ],
      ],
    );
    if (LiquidGlassStyle.enabled(context)) {
      return LiquidGlass(
        shape: RoundedRectangleBorder(borderRadius: radius),
        sheenExtent: _cardSheenExtent,
        child: ClipRRect(borderRadius: radius, child: rows),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _groupCardDecoration(context),
      child: rows,
    );
  }
}
