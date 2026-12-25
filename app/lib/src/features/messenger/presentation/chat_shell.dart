import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/app_layout.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/layout/feature_visibility.dart';
import '../../../core/layout/split_pane.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../shared/widgets/floating_chat_header.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/segmented_tab_bar.dart';
import '../../desk/data/desk_api.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../gadgets/presentation/gadgets_overlay.dart';
import '../../home/presentation/workspace_screen.dart';
import 'chat_page.dart' show DeferredDmDeskPanel;

/// What a host can ask of the shell.
class ChatShellController {
  void Function(String botId, String title)? _openApp;
  VoidCallback? _closeLibrary;

  /// Shows an app of the chat's desk.
  void openApp(String botId, String title) => _openApp?.call(botId, title);

  void closeLibrary() => _closeLibrary?.call();
}

/// The frame of a direct chat, for any conversation that has a room of its own on Decillion's
/// side: the collapsing avatar header, the Desk and Chat tabs (a desk pane beside the chat on a
/// wide window), the library drawer, and the gadgets over the chat. The conversation itself is
/// [chat], drawn by the host; it is told how much room the header and tabs take on top.
///
/// The sizes, glass, tabs and scrolling here are the direct chat's own, so a chat that is not a
/// direct chat (a connected messenger's) looks and moves the same.
class ChatShell extends StatefulWidget {
  const ChatShell({
    super.key,
    required this.dependencies,
    required this.title,
    required this.subtitle,
    required this.avatarBuilder,
    required this.chat,
    required this.library,
    this.spaceId = '',
    this.roomId = '',
    this.menu,
    this.actions = const [],
    this.subtitleColor,
    this.onTitleTap,
    this.embedded = false,
    this.bottomInset = 0,
    this.topInset = 0,
    this.controller,
    this.chatOnly = false,
  });

  /// No desk: a chat the person only looks at has no room of theirs behind it.
  final bool chatOnly;
  final AppDependencies dependencies;
  final String title;
  final String subtitle;
  final Color? subtitleColor;
  final Widget Function(double size) avatarBuilder;
  final VoidCallback? onTitleTap;

  /// The conversation: [topInset] is what the header and tabs cover.
  final Widget Function(BuildContext context, double topInset) chat;

  /// The library drawer (and the desktop flyout, as a [card]).
  final Widget Function(BuildContext context, {bool card}) library;

  /// The room on Decillion's side that carries this chat's desk. Empty until it is known.
  final String spaceId;
  final String roomId;
  final Widget? menu;
  final List<Widget> actions;
  final bool embedded;
  final double bottomInset;
  final double topInset;
  final ChatShellController? controller;

  @override
  State<ChatShell> createState() => _ChatShellState();
}

class _ChatShellState extends State<ChatShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final DeskController _desk = DeskController(DeskApi.of(widget.dependencies.service));

  /// 0 = Desk, 1 = Chat.
  int _surface = 1;
  bool _deskBeside = false;
  bool _libraryOpen = false;

  /// The desk has something on it (an app's window, a pin, a drawing). Until then the chat is all there is: no Desk tab
  /// and no desk pane, and they appear as soon as the desk's own poll sees the first thing.
  bool _hasDesk = false;

  /// The chat keeps its state (scroll, draft) when the desk appears and it moves into a split pane.
  final _chatKey = GlobalKey(debugLabel: 'chat-shell-chat');

  /// Collapse progress of the avatar header (0 expanded to 1 collapsed).
  double _collapse = 0;

  static const _tabsBarHeight = 62.0;
  static const _expanded = 132.0;
  static const _collapsed = 56.0;

  double get _headerHeight => _expanded + (_collapsed - _expanded) * _collapse;

  @override
  void initState() {
    super.initState();
    widget.controller
      ?.._openApp = (id, title) {
        _desk.open(id, title: title);
        if (_libraryOpen) setState(() => _libraryOpen = false);
        if (!_deskBeside && _surface != 0) setState(() => _surface = 0);
      }
      .._closeLibrary = () {
        if (_libraryOpen) setState(() => _libraryOpen = false);
        _scaffoldKey.currentState?.closeDrawer();
      };
    _desk.addListener(_deskChanged);
    FeatureVisibility.listenable.addListener(_deskChanged);
    _bind();
  }

  String get _deskKey => '${widget.spaceId}/${widget.roomId}';

  void _deskChanged() {
    final has = _desk.hasContent &&
        !FeatureVisibility.hidden(FeatureVisibility.desk, _deskKey, _desk.state.version);
    if (has == _hasDesk || !mounted) return;
    setState(() {
      _hasDesk = has;
      if (!has) _surface = 1;
    });
  }

  @override
  void dispose() {
    _desk.removeListener(_deskChanged);
    FeatureVisibility.listenable.removeListener(_deskChanged);
    // Its poll must stop with the screen: left running it reads the desk every few seconds for as long as the app lives.
    _desk.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ChatShell old) {
    super.didUpdateWidget(old);
    _bind();
  }

  void _bind() {
    if (widget.spaceId.isNotEmpty) _desk.attach(widget.spaceId, widget.roomId);
  }

  void _select(int v) {
    if (_surface == v) return;
    setState(() => _surface = v);
  }

  void _openLibrary() {
    if (_deskBeside) {
      setState(() => _libraryOpen = !_libraryOpen);
      return;
    }
    _scaffoldKey.currentState?.openDrawer();
  }

  bool _onScroll(ScrollNotification n) {
    // The desk tab has no collapsing bar. Beside the desk, the chat scrolls.
    if (_showDesk && !_deskBeside && _surface != 1) return false;
    if (n.metrics.axis != Axis.vertical) return false;
    final next = (n.metrics.pixels / 120).clamp(0.0, 1.0);
    if ((next - _collapse).abs() > 0.02) setState(() => _collapse = next);
    return false;
  }

  Widget _header(BuildContext context, {bool library = false}) {
    final canPop = Navigator.of(context).canPop();
    return FloatingChatHeader(
      height: _headerHeight,
      collapse: _collapse,
      title: widget.title,
      subtitle: widget.subtitle,
      subtitleColor: widget.subtitleColor,
      avatarBuilder: widget.avatarBuilder,
      onTap: widget.onTitleTap,
      leading: widget.embedded || !canPop
          ? null
          : IconButton(
              tooltip: context.l10n.back,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
      onRoom: library ? _openLibrary : null,
      actions: [
        ...widget.actions,
        if (_showDesk)
          IconButton(
            tooltip: context.l10n.hideDesk,
            visualDensity: VisualDensity.compact,
            onPressed: () {
              FeatureVisibility.hide(FeatureVisibility.desk, _deskKey, _desk.state.version);
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.hiddenUntilSomethingNew)));
            },
            icon: const Icon(Icons.visibility_off_outlined),
          ),
      ],
      menu: widget.menu,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      _deskBeside = _showDesk && box.maxWidth >= 900 && !AppHeightClass.fromHeight(box.maxHeight).isCompact;
      return _build(context);
    });
  }

  bool get _showDesk => !widget.chatOnly && _hasDesk;

  Widget _build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top + widget.topInset;
    final embedded = widget.embedded;
    final bottomInset = widget.bottomInset;
    final tabs = !_deskBeside && _showDesk;
    final chrome = _headerHeight + (tabs ? _tabsBarHeight : 0);

    Widget chatBody = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: widget.chat(context, topPad + chrome),
    );
    if (widget.spaceId.isNotEmpty) {
      chatBody = Stack(fit: StackFit.expand, children: [
        chatBody,
        WorkspaceGadgets(dependencies: widget.dependencies, spaceId: widget.spaceId, roomId: widget.roomId, compact: true),
      ]);
    }
    chatBody = KeyedSubtree(key: _chatKey, child: chatBody);

    Widget body;
    if (_deskBeside) {
      body = Stack(children: [
        SplitPane(
          storageKey: 'desk.direct',
          sideLabel: context.l10n.desk,
          swappable: true,
          minSideWidth: 220,
          minMainWidth: 320,
          defaultSideWidth: (total) => AppLayout.roomDeskPaneWidth(innerWidth: total, libraryWidth: 0),
          main: AppPane(
            child: Stack(children: [
              Positioned.fill(child: Column(children: [Expanded(child: chatBody)])),
              Positioned(top: topPad, left: 0, right: 0, child: _header(context, library: true)),
            ]),
          ),
          side: AppPane(
            child: DeferredDmDeskPanel(
              dependencies: widget.dependencies,
              controller: _desk,
              spaceId: widget.spaceId,
              roomId: widget.roomId,
              title: widget.title,
              board: true,
              topInset: 0,
              bottomInset: embedded ? bottomInset : 0,
            ),
          ),
        ),
        SpaceLibraryFlyout(
          open: _libraryOpen,
          top: topPad + _headerHeight,
          onDismiss: () => setState(() => _libraryOpen = false),
          builder: (_) => widget.library(context, card: true),
        ),
      ]);
    } else if (!_showDesk) {
      // Nothing on the desk yet: the chat alone, with the library button in the bar.
      body = Stack(children: [
        Positioned.fill(child: Column(children: [Expanded(child: chatBody)])),
        Positioned(top: topPad, left: 0, right: 0, child: _header(context, library: true)),
      ]);
    } else {
      body = Stack(children: [
        Positioned.fill(
          child: IndexedStack(
            index: _surface,
            sizing: StackFit.expand,
            children: [
              DeferredDmDeskPanel(
                dependencies: widget.dependencies,
                controller: _desk,
                spaceId: widget.spaceId,
                roomId: widget.roomId,
                title: widget.title,
                topInset: topPad + chrome,
                bottomInset: embedded ? bottomInset : 0,
              ),
              Column(children: [Expanded(child: chatBody)]),
            ],
          ),
        ),
        Positioned(
          top: topPad,
          left: 0,
          right: 0,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _header(context),
            SizedBox(
              height: _tabsBarHeight,
              child: Center(
                child: SegmentedTabBar(
                  selectedIndex: _surface,
                  onTap: _select,
                  labels: [context.l10n.desk, context.l10n.chat],
                  icons: const [Icons.dashboard_customize_outlined, Icons.forum_outlined],
                ),
              ),
            ),
          ]),
        ),
        PositionedDirectional(
          top: topPad + _headerHeight + 12,
          start: 12,
          child: GlassSurface(
            alpha: AppSurfaces.overlayAlphaOf(context),
            blur: AppSurfaces.blurSigmaOf(context),
            borderRadius: AppShape.borderRadius(context, 24),
            child: IconButton(tooltip: context.l10n.libraryLabel, onPressed: _openLibrary, icon: const Icon(Icons.menu_rounded)),
          ),
        ),
      ]);
    }

    final background = embedded ? Colors.transparent : Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: background,
      drawer: !_deskBeside
          ? Drawer(
              backgroundColor: Colors.transparent,
              width: math.min(340, MediaQuery.sizeOf(context).width * .88),
              child: GlassDrawerSurface(
                child: Padding(
                  padding: EdgeInsets.only(top: widget.topInset, bottom: embedded ? bottomInset : 0),
                  child: SafeArea(child: widget.library(context)),
                ),
              ),
            )
          : null,
      body: SafeArea(top: false, bottom: !embedded, child: body),
    );
  }
}
