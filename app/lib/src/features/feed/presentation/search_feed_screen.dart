import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/props/layout_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/layout/split_pane.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/docked_panel.dart';
import '../../../design/widgets/glow_painter.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/workspace_panel_motion.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/feed_post.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/rich_text/post_editor.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/floating_app_bar_layout.dart';
import '../../../shared/widgets/notifications_menu.dart';
import '../../../shared/widgets/workspace_header.dart';
import '../../assistant/presentation/today_controller.dart';
import '../../chats/presentation/chat_page.dart';
import '../../chats/presentation/messenger_panel.dart';
import '../../desk/presentation/widgets_library.dart';
import '../../explore/presentation/explore_landing.dart';
import '../../explore/presentation/explore_results.dart';
import '../../explore/presentation/explore_search.dart';
import '../../explore/presentation/explore_search_header.dart';
import '../../messengers/presentation/bridged_chat_view.dart';
import '../../settings/presentation/profile_menu.dart';
import 'following_page.dart';
import 'home_tab_bar.dart';
import 'search_feed_view_model.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';

/// Landing page. On a wide screen the feed sits to the left of Buddy
/// (chat + desk), which fills the right side. On a phone a floating pill
/// switches Chats, Explore and You, with the Decillion assistant's own round
/// button beside it: it opens the assistant's chat / desk page as a bottom
/// sheet over whichever tab is showing. You is the former top-right profile
/// sheet.
///
/// [assistant] is no tab of its own on a phone: the home opens on Chats.
enum HomeMobileTab { assistant, chats, explore, you }

class SearchFeedScreen extends StatefulWidget {
  const SearchFeedScreen({
    super.key,
    required this.dependencies,
    this.workspace = 'Home',
    this.onOpenWorkspace,
    this.onOpenSpaceRoom,
    this.initialMobileTab = HomeMobileTab.assistant,
    this.desktopShell = false,
    this.assistantAsks,
  });

  final AppDependencies dependencies;
  final String workspace;
  final ValueChanged<String>? onOpenWorkspace;

  /// Desktop shell: the window already has a navigation rail, so this screen
  /// always uses the desktop pane layout and never the phone tab shell.
  final bool desktopShell;

  /// Rings when the rail's assistant button is pressed.
  final Listenable? assistantAsks;

  /// Opens a project on the workspace page with [roomName] / [roomId]
  /// already selected (desk, chat, and the rest of that room).
  final void Function(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  )?
  onOpenSpaceRoom;

  /// Which phone tab to show on mount. The assistant on first land; the
  /// shell passes Chats when the workspace Home button returns here.
  final HomeMobileTab initialMobileTab;

  @override
  State<SearchFeedScreen> createState() => _SearchFeedScreenState();
}

class _SearchFeedScreenState extends State<SearchFeedScreen>
    with TickerProviderStateMixin {
  /// The posts pane's name in [PaneLayout]: its width and whether it is hidden.
  static const _feedPaneKey = 'home.feed';

  late final SearchFeedViewModel model;

  /// The panels' motion, the same as a workspace switch: the feed arrives
  /// like a switched-to workspace and leaves like one.
  late final AnimationController motion = workspaceMotionController(
    this,
    value: 0,
  );
  final scrollController = ScrollController();

  /// The brief + tasks card's data, and the page's own search.
  late final TodayController today;
  late final ExploreSearchController exploreSearch;

  late String _mobileSlot;

  bool _assistantOpen = false;

  /// The chat open beside Explore on a wide window; null shows the assistant.
  ChatSummary? _beside;

  /// Words handed to the assistant beside Explore, and which time that was.
  String _draft = '';
  int _drafts = 0;

  ChatSummary? _buddyChat;
  Object? _buddyError;
  bool _buddyLoading = true;

  @override
  void initState() {
    super.initState();
    _mobileSlot = switch (widget.initialMobileTab) {
      HomeMobileTab.assistant => FeatureSlots.homeChats,
      HomeMobileTab.chats => FeatureSlots.homeChats,
      HomeMobileTab.explore => FeatureSlots.homeExplore,
      HomeMobileTab.you => FeatureSlots.homeYou,
    };
    model = SearchFeedViewModel(
      dependencies: widget.dependencies,
      workspace: widget.workspace,
    );
    today = TodayController(widget.dependencies)..start();
    exploreSearch = ExploreSearchController(widget.dependencies, today: today)
      ..addListener(_onSearchChanged);
    model.load();
    widget.assistantAsks?.addListener(_onAssistantAsked);
    unawaited(_loadBuddy());
    motion.forward();
  }

  Future<void> _loadBuddy() async {
    try {
      final chat = await widget.dependencies.service.openSaved();
      if (!mounted) return;
      setState(() {
        _buddyChat = chat;
        _buddyLoading = false;
        _buddyError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buddyError = e;
        _buddyLoading = false;
      });
    }
  }

  /// Opens the workspace called [name] once the feed's panels have left.
  Future<void> _enterWorkspace(String name) async {
    final open = widget.onOpenWorkspace;
    if (open == null || motion.isAnimating) return;
    // Compact: the workspace is pushed over the feed like a direct chat, so
    // the feed stays as it is underneath instead of animating away.
    if (!_compact) await motion.reverse();
    if (mounted) open(name);
  }

  /// Opens a project with [roomName] selected, once the feed's panels have left.
  Future<void> _enterWorkspaceRoom(
    String spaceId,
    String name,
    String roomName,
    String roomId,
  ) async {
    final open = widget.onOpenSpaceRoom;
    if (open == null || motion.isAnimating) return;
    // Compact: pushed over the feed like a direct chat (no animate-away).
    if (!_compact) await motion.reverse();
    if (mounted) open(spaceId, name, roomName, roomId);
  }

  bool get _compact =>
      !widget.desktopShell &&
      MediaQuery.sizeOf(context).width < Breakpoints.expanded;

  String _searchShown = '';

  void _onSearchChanged() {
    if (!mounted) return;
    // New words, or another tab: the page starts at its top again.
    final now =
        '${exploreSearch.query}\n${exploreSearch.scope}\n${exploreSearch.chatFilter}';
    if (now != _searchShown && scrollController.hasClients) {
      scrollController.jumpTo(0);
    }
    _searchShown = now;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant SearchFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      model.setWorkspace(widget.workspace);
    }
  }

  @override
  void dispose() {
    widget.assistantAsks?.removeListener(_onAssistantAsked);
    exploreSearch
      ..removeListener(_onSearchChanged)
      ..dispose();
    today.dispose();
    scrollController.dispose();
    motion.dispose();
    model.dispose();
    super.dispose();
  }

  void _onAssistantAsked() => unawaited(_openAssistant());

  void _setMobileSlot(String slot) {
    if (_mobileSlot == slot) return;
    setState(() => _mobileSlot = slot);
  }

  /// Opens the assistant's chat / desk page as a bottom sheet: full screen
  /// by default, draggable to 2/3 of the screen or down to close.
  Future<void> _openAssistant({String draft = ''}) async {
    if (!_compact && AppWindowScope.supportingPane(context)) {
      setState(() {
        _beside = null;
        if (draft.isNotEmpty) {
          _draft = draft;
          _drafts++;
        }
      });
      return;
    }
    if (_assistantOpen) return;
    _assistantOpen = true;
    try {
      if (_buddyChat == null) {
        setState(() {
          _buddyLoading = true;
          _buddyError = null;
        });
        await _loadBuddy();
        if (!mounted) return;
        if (_buddyChat == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.couldNotOpenDecillionAssistant3('$_buddyError'),
              ),
            ),
          );
          return;
        }
      }
      await showAppSheet<void>(
        context,
        Builder(
          builder: (sheet) => _buddyPane(
            bottomInset: MediaQuery.viewPaddingOf(context).bottom,
            initialDraft: draft,
            onBack: () => Navigator.of(sheet).maybePop(),
          ),
        ),
        // It fills the screen as a page, back arrow and all; pulling the
        // header down still puts it away.
        showDragHandle: false,
        heightFactor: 1,
      );
    } finally {
      _assistantOpen = false;
    }
  }

  Future<void> _openComposer() async {
    final body = await showPostEditor(
      context,
      hint: context.l10n.shareYourAnalysis,
    );
    if (body == null || body.trim().isEmpty) return;
    final id = await model.publish(body.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          id != null
              ? context.l10n.postPublished
              : context.l10n.failedToPublish,
        ),
      ),
    );
  }

  void _toggleLike(FeedPost post) {
    final id = post.serverId;
    if (id == null) return;
    model.toggleLike(id, post.liked);
  }

  /// Explore: its field and tabs stay at the top, the rest scrolls under them.
  ///
  /// [phone] is the home tab layout, with the floating tab bar over its end.
  Widget _feedPane({required bool phone, double topInset = 0}) =>
      LayoutBuilder(
        builder: (context, box) {
          final pad = AppLayout.columnMargin(context, box.maxWidth);
          final bottom = phone ? 16 + HomeTabBar.occupied(context) : 32.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  pad,
                  topInset + context.metrics.barTop,
                  pad,
                  0,
                ),
                child: PlaceAccent(ColorProps.feed, child: ExploreSearchHeader(
                  controller: exploreSearch,
                  dependencies: widget.dependencies,
                  title: PageTop(
                    title: context.l10n.explore,
                    actions: [_bell()],
                  ),
                )),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, bottom),
                  child: exploreSearch.resting
                      ? ThemeSlotHost(
                          slot: ThemeChromeSlots.feedAssistant,
                          child: PlaceAccent(ColorProps.feed, child: ExploreLanding(
                            dependencies: widget.dependencies,
                            search: exploreSearch,
                            today: today,
                            posts: model.followingRecords,
                            onFollowing: () => unawaited(_openFollowing()),
                            shown:
                                !phone ||
                                _mobileSlot == FeatureSlots.homeExplore,
                          )),
                        )
                      : PlaceAccent(ColorProps.feed, child: ExploreResults(
                          controller: exploreSearch,
                          dependencies: widget.dependencies,
                          onAsk: (q) => unawaited(_openAssistant(draft: q)),
                          onOpenSpace: widget.onOpenWorkspace == null
                              ? null
                              : _enterWorkspace,
                        )),
                ),
              ),
            ],
          );
        },
      );

  /// The chat beside Explore.
  Widget _besidePane() {
    final chat = _beside;
    if (chat == null) {
      return KeyedSubtree(
        key: ValueKey('assistant-$_drafts'),
        child: _buddyPane(bottomInset: 0, initialDraft: _draft),
      );
    }
    final key = ValueKey('${chat.spaceId}/${chat.roomId}');
    return chat.isBridged
        ? PlaceAccent(ColorProps.chat, child: BridgedChatView(
            key: key,
            dependencies: widget.dependencies,
            chat: chat,
            embedded: true,
          ))
        : PlaceAccent(ColorProps.chat, child: ChatPage(
            key: key,
            dependencies: widget.dependencies,
            chat: chat,
            embedded: true,
          ));
  }

  /// The bar of a theme pack that draws its own.
  Widget? _packBar(BuildContext context) =>
      themeSlotSurface(context, FeatureSlots.workspaceHeader) == null
      ? null
      : _workspaceBar(context, false, anchored: true);

  /// The way to the notifications, at the top of every tab.
  Widget _bell() => NotificationsBell(
    dependencies: widget.dependencies,
    onOpenSpace: widget.onOpenWorkspace == null ? null : _enterWorkspace,
  );

  void _openWidgets() => showWidgetsLibrary(
    context,
    widget.dependencies,
    onOpenSpace: widget.onOpenWorkspace == null
        ? null
        : (name) => unawaited(_enterWorkspace(name)),
  );

  /// Full-bleed like Chats / Explore: glass fills under the floating tab bar;
  /// [bottomInset] is reserved inside chat/desk content only.
  ///
  /// [topInset] clears the floating app bar on a phone, where the assistant
  /// is a tab under it; the wide layouts draw their bar in the page column.
  Widget _buddyPane({
    required double bottomInset,
    double topInset = 0,
    VoidCallback? onBack,
    String initialDraft = '',
  }) {
    if (_buddyLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_buddyChat == null) {
      return Center(
        child: Padding(
          padding: context.insets(const EdgeInsets.all(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _buddyError == null
                    ? context.l10n.couldNotOpenDecillionAssistant2
                    : context.l10n.couldNotOpenDecillionAssistant3(
                        '$_buddyError',
                      ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: context.space(12)),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _buddyLoading = true;
                    _buddyError = null;
                  });
                  unawaited(_loadBuddy());
                },
                child: Text(context.l10n.retry),
              ),
            ],
          ),
        ),
      );
    }
    return PlaceAccent(ColorProps.chat, child: ChatPage(
      dependencies: widget.dependencies,
      chat: _buddyChat!,
      embedded: true,
      bottomInset: bottomInset,
      topInset: topInset,
      onBack: onBack,
      initialDraft: initialDraft,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = _compact;
    // Each tab has its own top. The floating bar shows on a phone only when the
    // theme pack brings one of its own.
    final ownBar =
        compact &&
        (themeSlotSurface(context, ThemeChromeSlots.floatingAppBar) != null ||
            themeSlotSurface(context, FeatureSlots.workspaceHeader) != null);
    final appBarInset = compact && !ownBar
        ? 0.0
        : FloatingAppBarLayout.contentInsetOf(context, compact);
    return Scaffold(
      extendBody: compact,
      body: Stack(
        children: [
          if (compact && ThemeChrome.paintsAtmosphere(context))
            Positioned.fill(
              child: CustomPaint(
                painter: GlowPainter(scheme.primary, scheme.tertiary),
              ),
            ),
          // Page content fills the safe area; each tab/rail reserves
          // [appBarInset] inside itself so scroll can pass under the bar.
          SafeArea(
            bottom: !compact,
            child: AnimatedBuilder(
              animation: model,
              builder: (context, _) => LayoutBuilder(
                builder: (context, box) {
                  if (compact) {
                    // Every tab sits straight on the page — the pack's scaffold
                    // colour plus the shell glow, exactly like Explore — so
                    // cards (which carry their own fill) read as raised in
                    // light and dark alike. No full-bleed veil per tab.
                    final phoneTabs = homePhoneTabsOf(context);
                    final tabIndex = phoneTabs.isEmpty
                        ? 0
                        : phoneTabs
                              .indexWhere((t) => t.slot == _mobileSlot)
                              .clamp(0, phoneTabs.length - 1);
                    Widget tabBody(String slot) {
                      if (slot == FeatureSlots.homeChats) {
                        return MessengerPanel(
                          dependencies: widget.dependencies,
                          embedded: true,
                          // The app bar and tab pill below float over this
                          // tab: what it opens must go to the app navigator,
                          // above them, not into a navigator inside the tab.
                          ownNavigator: false,
                          topContentInset: appBarInset,
                          bell: _bell(),
                          onOpenSpaceRoom: widget.onOpenSpaceRoom == null
                              ? null
                              : _enterWorkspaceRoom,
                          onOpenWorkspace: widget.onOpenWorkspace == null
                              ? null
                              : _enterWorkspace,
                        );
                      }
                      if (slot == FeatureSlots.homeExplore) {
                        return WorkspacePanelMotion(
                          animation: motion,
                          hiddenOffset: WorkspacePanelMotions.mobileOffset,
                          scaleFrom: WorkspacePanelMotions.mobileScale,
                          child: _feedPane(phone: true, topInset: appBarInset),
                        );
                      }
                      if (slot == FeatureSlots.homeYou) {
                        return _youTab(topInset: appBarInset);
                      }
                      final island = themeIslandOf(context, slot);
                      if (island != null) {
                        return Padding(
                          padding: EdgeInsets.only(top: appBarInset),
                          child: ThemeIslandHost(island: island),
                        );
                      }
                      return const SizedBox.shrink();
                    }

                    return IndexedStack(
                      index: tabIndex,
                      sizing: StackFit.expand,
                      children: [
                        for (final tab in phoneTabs) tabBody(tab.slot),
                      ],
                    );
                  }
                  // A tablet: Explore is the whole page. A wide window has the
                  // open chat beside it, the assistant until one is chosen.
                  final bar = _packBar(context);
                  if (!AppWindowScope.supportingPane(context)) {
                    return WorkspacePanelMotion(
                      animation: motion,
                      scaleFrom: WorkspacePanelMotions.centerScale,
                      child: AppPane(
                        child: Column(
                          children: [
                            ?bar,
                            Expanded(child: _feedPane(phone: false)),
                          ],
                        ),
                      ),
                    );
                  }
                  return SplitPane(
                    storageKey: _feedPaneKey,
                    sideLabel: context.l10n.homeFeed,
                    sideLeading: true,
                    collapsible: true,
                    minSideWidth: 280,
                    minMainWidth: AppLayout.flexiblePaneMin,
                    defaultSideWidth: (total) => AppLayout.paneWidths(
                      innerWidth: total,
                      leading: false,
                      trailing: true,
                    ).trailing,
                    side: WorkspacePanelMotion(
                      animation: motion,
                      hiddenOffset: WorkspacePanelMotions.left,
                      child: AppPane(
                        child: Column(
                          children: [
                            ?bar,
                            Expanded(
                              key: const ValueKey('home-feed'),
                              child: ChatBeside(
                                show: (chat) => setState(() => _beside = chat),
                                child: _feedPane(phone: false),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    main: WorkspacePanelMotion(
                      animation: motion,
                      scaleFrom: WorkspacePanelMotions.centerScale,
                      child: AppPane(
                        child: KeyedSubtree(
                          key: const ValueKey('home-assistant-pane'),
                          child: _besidePane(),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // Phones keep the floating pill. Desktop draws its bar in the page
          // column.
          if (ownBar)
            SafeArea(
              bottom: false,
              child: ThemeSlotHost(
                slot: ThemeChromeSlots.floatingAppBar,
                child: ThemeSlotHost(
                  slot: FeatureSlots.workspaceHeader,
                  child: _workspaceBar(context, compact),
                ),
              ),
            ),
          if (compact) ..._phoneTabBar(scheme),
        ],
      ),
    );
  }

  /// The phone's floating tab pill, with the assistant's round button beside
  /// it.
  List<Widget> _phoneTabBar(ColorScheme scheme) {
    final session = widget.dependencies.sessionController;
    final page = context.palette.page;
    return [
      // What scrolls under the bar fades into the page before it.
      if (context.style(LayoutProps.navigation) == NavigationLook.floating)
        Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: 120 + MediaQuery.viewPaddingOf(context).bottom,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, .62],
                colors: [page.withValues(alpha: 0), page],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: ThemeSlotHost(
          slot: ThemeChromeSlots.homeTabBar,
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => HomeTabBar(
              selectedSlot: _mobileSlot,
              onSelect: _setMobileSlot,
              assistant: _buddyChat,
              assistantUserId: session.session?.accountId ?? '',
              onOpenAssistant: _openAssistant,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _workspaceBar(
    BuildContext context,
    bool compact, {
    bool anchored = false,
  }) =>
      // Rebuilt when the account's avatar changes.
      ListenableBuilder(
        listenable: widget.dependencies.sessionController,
        builder: (context, _) => WorkspaceHeader(
          compact: compact,
          anchored: anchored,
          feed: true,
          onOpenNotifications: () => showNotificationsMenu(
            context,
            widget.dependencies,
            onOpenSpace: widget.onOpenWorkspace == null
                ? null
                : _enterWorkspace,
          ),
          unreadNotifications: 0,
          handle: widget.dependencies.sessionController.session?.handle ?? '',
          accountId:
              widget.dependencies.sessionController.session?.accountId ?? '',
          avatar: widget.dependencies.service.avatarImage(
            widget.dependencies.sessionController.avatar,
          ),
          // Profile and admin live in Settings. Widgets stays: pinned windows
          // are not a settings section.
          onOpenWidgetsLibrary: _openWidgets,
        ),
      );

  /// Phone "You" tab — the settings hub (account, every settings section,
  /// Wallet, Developer API, Log out) as the one page, like Telegram's
  /// Settings tab.
  Widget _youTab({required double topInset}) {
    return ListenableBuilder(
      listenable: widget.dependencies.sessionController,
      builder: (context, _) => ThemeSlotHost(
        slot: FeatureSlots.homeYou,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.metrics.gutter,
                topInset + context.metrics.barTop,
                context.metrics.gutter,
                0,
              ),
              child: PageTop(title: context.l10n.you, actions: [_bell()]),
            ),
            Expanded(
              child: PlaceAccent(ColorProps.settings, child: YouSettingsTab(
                dependencies: widget.dependencies,
                topInset: 0,
                bottomInset: 16 + HomeTabBar.occupied(context),
                onOpenWidgets: _openWidgets,
              )),
            ),
          ],
        ),
      ),
    );
  }

  /// The posts of the people, agents and spaces the person follows.
  Future<void> _openFollowing() => showPageOrDock(
    context,
    (_) => PlaceAccent(ColorProps.feed, child: FollowingPage(
      model: model,
      dependencies: widget.dependencies,
      onPost: _openComposer,
      onLike: _toggleLike,
    )),
  );
}

