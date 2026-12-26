import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/active_timer.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/layout/feature_visibility.dart';
import '../../../design/layout/split_pane.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/floating_chat_header.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/library_presence.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/pet/decillion_look.dart';
import '../../../shared/pet/pet.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../../shared/widgets/report_dialog.dart';
import '../../calls/presentation/call_page.dart' deferred as call_page;
import '../../conversation/presentation/widgets/room_chat.dart';
import '../../conversation/presentation/widgets/room_chat_chrome.dart';
import '../../desk/data/desk_api.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk_host/presentation/deferred_desk_panel.dart';
import '../../gadgets/presentation/gadgets_overlay.dart';
import '../../messengers/presentation/bridged_chat_view.dart';
import '../../tools/presentation/connect/add_app.dart';
import '../../tools/presentation/connect/mcp_connect_dialog.dart';
import '../../voice/live/live_voice_backend.dart';
import '../../voice/live/live_voice_controller.dart';
import '../../voice/live/live_voice_model.dart';
import '../../workspace/presentation/workspace_entry.dart' as entry;
import '../../workspace/presentation/workspace_library.dart';
import '../../workspace/presentation/workspace_library_flyout.dart';
import 'agent_voice_sheet.dart';
import 'widgets/brain_status.dart';

part 'chat_page/agents.dart';
part 'chat_page/conversation.dart';
part 'chat_page/desk.dart';
part 'chat_page/header.dart';
part 'chat_page/library.dart';
part 'chat_page/state.dart';

/// The call screen and a direct chat's desk, each loaded on first use.
final _callPage = DeferredLoader(() => call_page.loadLibrary());

/// Loads what a direct chat opens (calls, its desk).
Future<void> loadChatScreens() async {
  await _callPage.ensure();
  await loadDeskPanel();
}

/// The assistant's chat, or null after saying that it could not be opened.
Future<ChatSummary?> openAssistantChat(
  BuildContext context,
  AppDependencies dependencies,
) async {
  try {
    return await dependencies.service.openSaved();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.couldNotOpenDecillionAssistant3('$e')),
        ),
      );
    }
    return null;
  }
}

/// Opens [chat]: on a wide screen a direct chat (or personal Buddy) is a
/// full-height sheet stuck to the trailing edge; project rooms and compact
/// widths keep a full-page push
/// on the root navigator (so an embedded chats tab never hosts the chat).
Future<void> showChat(
  BuildContext context,
  AppDependencies dependencies,
  ChatSummary chat,
) {
  final beside = context.getInheritedWidgetOfExactType<ChatBeside>();
  if (beside != null && (chat.isBridged || chat.direct)) {
    beside.show(chat);
    return Future.value();
  }
  // A chat on another messenger has its own page, opened the same way.
  if (chat.isBridged) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
    final page = PlaceAccent(ColorProps.chat, child: BridgedChatView(dependencies: dependencies, chat: chat));
    if (wide) {
      return showFloatingPanel(context, page, maxWidth: 720, maxHeight: 860, barrierLabel: context.l10n.closeChat);
    }
    return Navigator.of(context, rootNavigator: true).push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
  if (wide && chat.direct) {
    return showFloatingPanel(
      context,
      PlaceAccent(ColorProps.chat, child: ChatPage(dependencies: dependencies, chat: chat, asModal: true)),
      maxWidth: 720,
      maxHeight: 860,
      barrierLabel: context.l10n.closeChat,
    );
  }
  return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
          builder: (_) =>
              PlaceAccent(ColorProps.chat, child: ChatPage(dependencies: dependencies, chat: chat))));
}

/// One conversation of the messenger, direct or a project room. Direct chats
/// use a Chat/Desk dual-tab shell (like a space room); each participant has
/// their own desk. Every direct gets a collapsible avatar header above the
/// tabs — agents show their creature (as in the Expo client); person↔person
/// uses that peer's picture. The menu of an AI's chat has a voice call.
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.dependencies,
    required this.chat,
    this.asModal = false,
    this.embedded = false,
    this.bottomInset = 0,
    this.topInset = 0,
    this.onBack,
    this.initialDraft = '',
  });

  final AppDependencies dependencies;
  final ChatSummary chat;

  /// Text the composer starts with (Explore's "Ask Buddy" hands its query
  /// over this way); the person still has to press send.
  final String initialDraft;

  /// Shown as a floating desktop panel: close control instead of back-to-list.
  final bool asModal;

  /// Hosted inside the home Buddy tab (no back/close; respects [bottomInset]).
  final bool embedded;

  /// Extra bottom padding when embedded under the home tab pill.
  final double bottomInset;

  /// Extra top space when embedded under a floating app bar (the phone home's
  /// Assistant tab), so the avatar header and tabs start below it.
  final double topInset;

  /// Leaves an [embedded] chat: it then has the back arrow of a page.
  final VoidCallback? onBack;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends _ChatPageBase
    with
        _ChatPageConversation,
        _ChatPageAgents,
        _ChatPageLibrary,
        _ChatPageDesk,
        _ChatPageHeader {
  @override
  ChatSummary get chat => _chat;

  /// Where the open conversation's messages live: the thread, else the room.
  @override
  String get _roomId => _thread?.id ?? chat.roomId;

  @override
  BuddyService get _service => widget.dependencies.service;

  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';

  @override
  bool get _isAiChat =>
      chat.isBuddy || (chat.direct && (chat.peer?.isAgent ?? false));

  @override
  void _hint(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  @override
  void initState() {
    super.initState();
    _desk.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_chromeChanged);
    _roomChrome.addListener(_chromeChanged);
    _poll = ActiveTimer.periodic(const Duration(seconds: 1), (_) {
      _tick++;
      final fast = _page.working.isNotEmpty || DateTime.now().isBefore(_fastUntil);
      if (fast || _tick % 3 == 0) _load();
    });
    unawaited(_boot());
  }

  /// Bind Direct space (desk / mentionable agents), then load messages + agents.
  Future<void> _boot() async {
    unawaited(_showCached());
    if (chat.direct) {
      try {
        final enriched = await _service.ensureDirectSpace(chat);
        if (!mounted) return;
        if (enriched.spaceId != chat.spaceId ||
            enriched.roomId != chat.roomId ||
            enriched.peer?.botId != chat.peer?.botId ||
            enriched.peer?.kind != chat.peer?.kind) {
          setState(() => _chat = enriched);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    // Wide windows show the desk beside the chat; phones show it as a tab.
    // Both read the same desk, so bind it whenever this direct chat has one.
    _bindDesk();
    if (_isAiChat) {
      _voice = LiveVoiceController(
        backend: ServiceLiveVoiceBackend(_service, peer: _peerId),
      )..addListener(_onVoice);
      unawaited(_voice?.loadConfig());
    }
    await Future.wait([_load(), _loadAgents()]);
  }

  void _onVoice() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _poll?.cancel();
    _desk.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_chromeChanged);
    _roomChrome.removeListener(_chromeChanged);
    _desk.dispose();
    _voice?.removeListener(_onVoice);
    _voice?.dispose();
    _draft?.dispose();
    super.dispose();
  }

  @override
  String get _peerId => chat.peer?.id ?? chat.roomId;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // The library needs its icon rail plus a readable list, and the chat
        // needs a composer. Below that, phones and narrow columns keep the
        // drawer and the Desk/Chat tabs.
        final wide = chat.direct &&
            box.maxWidth >= 900 &&
            !AppHeightClass.fromHeight(box.maxHeight).isCompact;
        final beside = wide && _hasDesk;
        _deskBeside = beside;
        if (wide &&
            chat.spaceId.isNotEmpty &&
            (_desk.spaceId != chat.spaceId || _desk.room != chat.roomId)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _bindDesk();
          });
        }
        return _buildChat(context, box);
      },
    );
  }

  /// The phone home's tab pill, put away on the Assistant tab.
  Widget _buildChat(BuildContext context, BoxConstraints box) {
    final peer = chat.peer;
    final canPop = Navigator.of(context).canPop();
    final modal = widget.asModal;
    final embedded = widget.embedded;
    final receipts = chat.direct && !chat.saved && !(peer?.isAgent ?? false);
    final topPad = MediaQuery.paddingOf(context).top + widget.topInset;
    final bottomInset = widget.bottomInset;
    final chrome = _chromeHeight;
    // Every direct chat keeps the collapsing avatar. Phones add Desk/Chat
    // tabs; a wide window puts the desk in a pane instead.
    final useOuterAvatar = chat.direct;

    Widget chatBody = KeyedSubtree(
      child: RoomChat(
        inputController: _draft,
        room: chat.title,
        messages: _page.messages,
        // A talk with one agent: its words lie on the page, with no name or face
        // repeated beside them.
        plainAgents: _isAiChat,
        working: chat.saved && _page.working.isEmpty ? '' : _page.working,
        workingDetail: _page.workingDetail,
        me: _me,
        dependencies: widget.dependencies,
        spaceId: chat.spaceId,
        roomId: _roomId,
        // Threads are a spaces.room concept — not used for Expo DMs.
        threadRoomId: chat.direct ? '' : chat.roomId,
        threadTitle: chat.direct ? '' : (_thread?.title ?? ''),
        onThread: chat.direct ? null : _switchThread,
        canModerate: chat.canModerate,
        loading: _initialLoading,
        mentionable: _agents,
        direct: chat.direct,
        saved: chat.saved,
        peerId: _peerId,
        onSend: _send,
        onEdit: (m, body) => _change(() => chat.direct
            ? _service.editDirectMessage(m.id, body)
            : _service.editRoomMessage(m.id, body)),
        onDelete: (m) => _change(() => chat.direct
            ? _service.deleteDirectMessage(m.id)
            : _service.deleteRoomMessage(chat.spaceId, m.id)),
        onReport: (m) => reportToAdmins(context, _service,
            spaceId: chat.spaceId,
            roomId: _roomId,
            peer: chat.direct ? _peerId : '',
            messageId: m.id),
        onTyping: chat.saved
            ? null
            : (chat.direct
                ? () => unawaited(
                    _service.directTyping(_peerId).catchError((_) {}))
                : _typing),
        typing: _page.typing,
        receipts: receipts,
        peerSeenAt: _page.peerSeenAt,
        composerNotice: chat.canSend
            ? null
            : chat.blocked
                ? context.l10n.youBlockedThisChatUnblockIt
                : context.l10n.youCanTReplyToThis,
        chrome: useOuterAvatar ? _roomChrome : null,
        headerActions: useOuterAvatar
            ? const []
            : [
                if (_showDualTabs)
                  IconButton(
                    tooltip: context.l10n.libraryLabel,
                    icon: const Icon(AppIcons.menu),
                    onPressed: _openLibrary,
                  ),
                ..._callActions(),
                SizedBox(width: context.space(2)),
                _menu(),
              ],
        bare: true,
        flat: embedded || chat.direct,
        showListHeader: !useOuterAvatar,
        topContentInset: chat.direct ? topPad + chrome : 0,
        bottomContentInset: embedded ? bottomInset : 0,
        hint: chat.isBuddy
            ? inlineText(context, 'Message the assistant', 'پیام به دستیار')
            : chat.direct && !(peer?.isAgent ?? false)
            ? inlineText(context, 'Message', 'پیام')
            : inlineText(
                context,
                'Message ${chat.title}',
                'پیام به ${chat.title}',
              ),
        subtitle: chat.isBuddy
            ? context.l10n.yourPersonalAssistant
            : chat.direct
                ? (peer == null
                    ? appL10n.data('Direct chat')
                    : [
                        if (peer.handle.isNotEmpty) '@${peer.handle}',
                        peer.isAgent ? appL10n.data('Agent') : appL10n.data('Direct chat'),
                      ].join(' · '))
                : chat.spaceName,
        memberNames: {
          if (peer != null && peer.id.isNotEmpty) peer.id: peer.displayName,
        },
        leading: embedded || useOuterAvatar
            ? null
            : (modal || canPop
                ? IconButton(
                    tooltip: modal ? context.l10n.close : context.l10n.backToChats,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(modal
                        ? AppIcons.close
                        : AppIcons.chevronBack))
                : null),
        avatar: useOuterAvatar
            ? null
            : ChatAvatar(chat: chat, radius: 21),
        hasMore: _page.hasMore,
        loadingOlder: _loadingOlder,
        onLoadOlder: _loadOlder,
      ),
    );

    // Outside the workspace shell (home chats), space gadgets still float
    // over this page; Buddy's own stay universal on the app overlay.
    if (!chat.isBuddy && chat.spaceId.isNotEmpty) {
      chatBody = Stack(
        fit: StackFit.expand,
        children: [
          chatBody,
          WorkspaceGadgets(
            dependencies: widget.dependencies,
            spaceId: chat.spaceId,
            roomId: _roomId,
            compact: true,
          ),
        ],
      );
    }

    if (chat.direct) chatBody = KeyedSubtree(key: _chatKey, child: chatBody);

    Widget body;
    if (_deskBeside) {
      body = Stack(
        children: [
          // The chat and its desk: the desk's width is the person's to drag,
          // and the two can trade places (kept per kind of chat).
          SplitPane(
            storageKey: chat.isBuddy ? 'desk.assistant' : 'desk.direct',
            sideLabel: context.l10n.desk,
            swappable: true,
            minSideWidth: 220,
            minMainWidth: 320,
            defaultSideWidth: (total) =>
                AppLayout.roomDeskPaneWidth(innerWidth: total, libraryWidth: 0),
            main: AppPane(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Column(
                      children: [
                        if (chat.isBuddy)
                          BrainStatusBar(dependencies: widget.dependencies),
                        Expanded(child: chatBody),
                      ],
                    ),
                  ),
                  Positioned(
                    top: topPad,
                    left: 0,
                    right: 0,
                    child: FloatingChatHeader(
                      onTap: _openPeer,
                      title: chat.title,
                      subtitle: _headerSubtitle,
                      avatarBuilder: _headerAvatar,
                      leading: _back(context),
                      onRoom: _openLibrary,
                      actions: _directHeaderActions(),
                      menu: _menu(),
                    ),
                  ),
                ],
              ),
            ),
            side: AppPane(
              child: DeferredDmDeskPanel(
                dependencies: widget.dependencies,
                controller: _desk,
                spaceId: chat.spaceId,
                roomId: chat.roomId,
                title: chat.title,
                board: true,
                topInset: 0,
                bottomInset: embedded ? bottomInset : 0,
              ),
            ),
          ),
            SpaceLibraryFlyout(
              open: _libraryOpen,
              top: topPad + _avatarHeaderHeight,
              onDismiss: () => setState(() => _libraryOpen = false),
              builder: (_) => _library(card: true),
            ),
        ],
      );
    } else if (!_showDualTabs) {
      final column = Column(
        children: [
          if (chat.isBuddy)
            BrainStatusBar(dependencies: widget.dependencies),
          Expanded(child: chatBody),
        ],
      );
      body = !chat.direct
          ? column
          : Stack(
              children: [
                // Nothing on the desk yet: the chat alone, the library button in the bar.
                Positioned.fill(child: column),
                Positioned(
                  top: topPad,
                  left: 0,
                  right: 0,
                  child: FloatingChatHeader(
                    onTap: _openPeer,
                    title: chat.title,
                    subtitle: _headerSubtitle,
                    avatarBuilder: _headerAvatar,
                    leading: _back(context),
                    onRoom: _openLibrary,
                    actions: _directHeaderActions(),
                    menu: _menu(),
                  ),
                ),
              ],
            );
    } else {
      body = Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _surface,
              sizing: StackFit.expand,
              children: [
                DeferredDmDeskPanel(
                  dependencies: widget.dependencies,
                  controller: _desk,
                  spaceId: chat.spaceId,
                  roomId: chat.roomId,
                  title: chat.title,
                  topInset: topPad + chrome,
                  bottomInset: embedded ? bottomInset : 0,
                  // On the desk the call button joins the desk's bottom
                  // row, after the grid / whiteboard switch.
                  trailing: _isAiChat
                      ? VoiceFab(
                          active: _voice?.active ?? false,
                          onPressed: _openVoiceSheet,
                          mini: true,
                        )
                      : null,
                ),
                Column(
                  children: [
                    if (chat.isBuddy)
                      BrainStatusBar(dependencies: widget.dependencies),
                    Expanded(child: chatBody),
                  ],
                ),
              ],
            ),
          ),
          // Avatar then Desk/Chat tabs — tabs sit under the avatar and ride
          // up as it collapses. Person DMs match agent chrome; only the
          // avatar widget differs (peer picture vs the agent's creature).
          Positioned(
            top: topPad,
            left: 0,
            right: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingChatHeader(
                  onTap: _openPeer,
                  title: chat.title,
                  subtitle: _headerSubtitle,
                  avatarBuilder: _headerAvatar,
                  leading: _back(context),
                  onRoom: _openLibrary,
                  actions: _directHeaderActions(),
                  menu: _menu(),
                ),
                SizedBox(
                  height: _tabsBarHeight,
                  child: Center(
                    child: SegmentedTabBar(
                      selectedIndex: _surface,
                      onTap: _selectSurface,
                      labels: [context.l10n.desk, context.l10n.chat],
                      icons: const [
                        AppIcons.layoutDashboard,
                        AppIcons.messagesSquare,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // The home Buddy tab hosts this inside glass — stay clear so the frost
    // shows. Full-page pushes and floating panels need an opaque theme fill
    // or dark mode falls through to a white route backdrop.
    final background = embedded
        ? Colors.transparent
        : Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: background,
      drawer: chat.direct && !_deskBeside
          ? Drawer(
              backgroundColor: Colors.transparent,
              width: math.min(340, MediaQuery.sizeOf(context).width * .88),
              child: GlassDrawerSurface(
                // Embedded under the home app bar and tab pill, which float
                // over this page: keep the library clear of both.
                child: Padding(
                  padding: EdgeInsets.only(
                    top: widget.topInset,
                    bottom: embedded ? bottomInset : 0,
                  ),
                  child: SafeArea(child: _library()),
                ),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        bottom: !embedded,
        child: body,
      ),
    );
  }
}

