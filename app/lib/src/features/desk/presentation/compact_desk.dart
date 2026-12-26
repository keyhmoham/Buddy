import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../elpian/core/media.dart';
import '../../../shared/elpian/frontend_presentation.dart'
    show CompactHint, FrontendDisplay, FrontendPresentation;
import '../domain/desk_models.dart';
import 'compact_board.dart';
import 'compact_widget_tile.dart';
import 'desk_controller.dart';
import 'desk_dock.dart';
import 'pinned_desk.dart';
import 'tool_avatar.dart';

/// Below this width the desk is a [CompactDesk]; at and above it, the
/// floating card windows of the desktop.
const double compactDeskWidth = 600;

/// The desk on a phone: every window as a compact widget on a board — the
/// minimal information about its data, laid out for its size and shape —
/// that opens the full frontend in a bottom sheet when tapped. Widgets are
/// arranged by dragging (long-press, then move); the menu of each sets its
/// size (small 1×1, medium 2×1, large 2×2 cells) and shape (card, squircle,
/// pill, circle, leaf), pins or deletes it. Putting the sheet away leaves
/// the widget on the board; only Delete in its menu removes it. The
/// arrangement is kept on the node with the window (its `compact`), so it
/// follows the person.
class CompactDesk extends StatefulWidget {
  const CompactDesk({
    super.key,
    required this.controller,
    required this.windowContent,
    required this.pinPreview,
    this.emptyState,
    this.topInset = 0,
    this.floatOnOpen = false,
    this.layoutSwitch,
    this.trailing,
  });

  final DeskController controller;

  /// A window's frontend; shown compact on the board and in full in the
  /// sheet (the enclosing [FrontendPresentation] says which).
  final Widget Function(BuildContext context, DeskWindow window) windowContent;
  final Widget Function(DeskPin pin) pinPreview;
  final Widget? emptyState;
  final double topInset;

  /// Open a tapped widget as a floating card ([DeskController.present])
  /// instead of a bottom sheet. The desktop room desk uses this.
  final bool floatOnOpen;

  /// Drawn at the bottom right, in the dock's row: the shortcut to the
  /// whiteboard on a narrow desk.
  final Widget? layoutSwitch;

  /// Drawn after [layoutSwitch], at the right end of the dock's row: the
  /// host's own control (the assistant's call button).
  final Widget? trailing;

  @override
  State<CompactDesk> createState() => CompactDeskState();
}

class CompactDeskState extends State<CompactDesk> {
  static const double _gap = 12;
  static const double _side = 16;
  static const _motion = Duration(milliseconds: 380);
  static const _curve = Curves.easeOutCubic;

  final _scroll = ScrollController();
  final _board = GlobalKey();

  /// Looks frontends asked for (by window), until the person chooses one.
  final Map<String, CompactHint> _hints = {};

  /// Widgets that just arrived, highlighted for a moment.
  final Set<String> _fresh = {};
  final List<Timer> _timers = [];
  Set<String> _seen = {};
  String _scope = '';

  // Dragging: the widget, its board order as it would land, the finger in
  // board coordinates and where it holds the widget.
  String? _dragId;
  List<String>? _dragOrder;
  Offset _finger = Offset.zero;
  Offset _grab = Offset.zero;

  DeskController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
    _changed();
  }

  @override
  void didUpdateWidget(CompactDesk old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    for (final t in _timers) {
      t.cancel();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final scope = '${c.spaceId}/${c.room}';
    final ids = {for (final w in c.state.windows) w.id};
    if (scope != _scope) {
      _scope = scope;
      _seen = c.loaded ? ids : {};
      _fresh.clear();
    } else if (c.loaded) {
      final arrived = ids.difference(_seen);
      if (_seen.isNotEmpty && arrived.isNotEmpty) {
        _fresh.addAll(arrived);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _reveal(arrived.last),
        );
        _timers.add(
          Timer(const Duration(milliseconds: 1600), () {
            if (mounted) setState(() => _fresh.removeAll(arrived));
          }),
        );
      }
      _seen = ids;
    }
    setState(() {});
  }

  /// The look of [w]'s widget: the person's choice, else its frontend's
  /// hint, else a medium card.
  (String shape, String size) _look(DeskWindow w) {
    final hint = _hints[w.id];
    String pick(
      String? chosen,
      String? hinted,
      List<String> allowed,
      String fallback,
    ) => allowed.contains(chosen)
        ? chosen!
        : allowed.contains(hinted)
        ? hinted!
        : fallback;
    return (
      pick(w.compact?.shape, hint?.shape, DeskCompact.shapes, 'card'),
      pick(w.compact?.size, hint?.size, DeskCompact.sizes, 'medium'),
    );
  }

  int _columns(double width) =>
      math.max(2, ((width - 2 * _side + _gap) / (168 + _gap)).floor());

  ({Map<String, Rect> rects, double height}) _layout(
    List<DeskWindow> windows,
    double width,
  ) {
    final columns = _columns(width);
    final cell = (width - 2 * _side - _gap * (columns - 1)) / columns;
    final slots = packBoard([
      for (final w in windows) boardSpan(_look(w).$2, _look(w).$1, columns),
    ], columns);
    final rects = <String, Rect>{};
    var rows = 0;
    for (var i = 0; i < windows.length; i++) {
      final s = slots[i];
      rows = math.max(rows, s.row + s.span.rows);
      rects[windows[i].id] = Rect.fromLTWH(
        _side + s.column * (cell + _gap),
        s.row * (cell + _gap),
        s.span.columns * cell + (s.span.columns - 1) * _gap,
        s.span.rows * cell + (s.span.rows - 1) * _gap,
      );
    }
    return (
      rects: rects,
      height: rows == 0 ? 0 : rows * cell + (rows - 1) * _gap,
    );
  }

  List<DeskWindow> _windows() {
    final focus = c.focusTool;
    // A minimized card is only the floating window put away. The widget
    // stays on the board until it is deleted from its menu.
    final board = [
      for (final w in c.state.boardOrder)
        if (focus == null || w.tool == focus) w,
    ];
    final order = _dragOrder;
    if (order == null) return board;
    final byId = {for (final w in board) w.id: w};
    return [
      for (final id in order)
        if (byId[id] != null) byId[id]!,
    ];
  }

  void _reveal(String id) {
    final box = _board.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scroll.hasClients) return;
    final rect = _layout(_windows(), box.size.width).rects[id];
    if (rect == null) return;
    final view = _scroll.position.viewportDimension;
    final top = rect.top + widget.topInset;
    if (top >= _scroll.offset &&
        top + rect.height <= _scroll.offset + view - 160) {
      return;
    }
    _scroll.animateTo(
      math.min(_scroll.position.maxScrollExtent, math.max(0, top - 24)),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
  }

  Offset _toBoard(Offset global) {
    final box = _board.currentContext!.findRenderObject()! as RenderBox;
    return box.globalToLocal(global);
  }

  void _dragStart(DeskWindow w, LongPressStartDetails d, Rect rect) {
    HapticFeedback.mediumImpact();
    c.beginInteraction();
    setState(() {
      _dragId = w.id;
      _dragOrder = [for (final x in _windows()) x.id];
      _finger = _toBoard(d.globalPosition);
      _grab = _finger - rect.topLeft;
    });
  }

  void _dragMove(LongPressMoveUpdateDetails d, double width) {
    final id = _dragId;
    if (id == null) return;
    _finger = _toBoard(d.globalPosition);
    // The widget under the finger gives the dragged one its place.
    final layout = _layout(_windows(), width);
    final order = [..._dragOrder!];
    for (final e in layout.rects.entries) {
      if (e.key != id && e.value.contains(_finger)) {
        final to = order.indexOf(e.key);
        order
          ..remove(id)
          ..insert(to, id);
        break;
      }
    }
    // Near the edges the board scrolls along.
    if (_scroll.hasClients) {
      final view = _scroll.position.viewportDimension;
      final y =
          d.globalPosition.dy -
          (context.findRenderObject()! as RenderBox)
              .localToGlobal(Offset.zero)
              .dy;
      final step = y < widget.topInset + 72
          ? -12.0
          : y > view - 180
          ? 12.0
          : 0.0;
      if (step != 0) {
        _scroll.jumpTo(
          (_scroll.offset + step).clamp(0.0, _scroll.position.maxScrollExtent),
        );
      }
    }
    setState(() => _dragOrder = order);
  }

  void _dragEnd() {
    final id = _dragId, order = _dragOrder;
    c.endInteraction();
    setState(() {
      _dragId = null;
      _dragOrder = null;
    });
    if (id == null || order == null) return;
    final before = [for (final w in c.state.boardOrder) w.id];
    // Its place among every widget (others may be hidden by a focus).
    final next = order.indexOf(id);
    final anchor = next + 1 < order.length ? order[next + 1] : null;
    final rest = [...before]..remove(id);
    final at = anchor == null ? rest.length : rest.indexOf(anchor);
    if (before.indexOf(id) != at) c.arrange(id, order: at);
  }

  /// Opens [w] in full: a floating card when [CompactDesk.floatOnOpen], else
  /// a bottom sheet.
  void _openFull(DeskWindow w) {
    if (widget.floatOnOpen) {
      c.present(w.id);
      return;
    }
    openSheet(w);
  }

  /// Opens [w] in full, in a bottom sheet.
  Future<void> openSheet(DeskWindow w) {
    final media = ElpianMediaScope.maybeOf(context);
    Widget body = WindowSheet(
      controller: c,
      windowId: w.id,
      content: (window) => FrontendPresentation(
        display: FrontendDisplay.sheet,
        child: KeyedSubtree(
          key: ValueKey('sheet-${window.id}'),
          child: Builder(
            builder: (context) => widget.windowContent(context, window),
          ),
        ),
      ),
    );
    if (media != null) body = ElpianMediaScope(resolver: media, child: body);
    return showAppSheet<void>(context, body, heightFactor: .9);
  }

  Future<void> _menu(DeskWindow w) async {
    final (shape, size) = _look(w);
    // A sheet on phones; the desktop room desk gets a floating panel.
    await showAppPicker<void>(
      context: context,
      maxWidth: 380,
      isScrollControlled: true,
      builder: (_) => WidgetMenu(
        window: w,
        shape: shape,
        size: size,
        pinned: c.isPinned(w),
        onLook: (shape, size) => c.arrange(w.id, shape: shape, size: size),
        onOpen: () => _openFull(w),
        onPin: () => c.togglePin(w),
        onClose: () => c.close(w.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final windows = _windows();
    final ends = [
      if (widget.layoutSwitch != null) widget.layoutSwitch!,
      if (widget.trailing != null) widget.trailing!,
    ];
    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              final layout = _layout(windows, width);
              // Minimized windows stay in the dock; only a truly empty desk
              // shows the empty state.
              if (windows.isEmpty &&
                  c.state.windows.isEmpty &&
                  widget.emptyState != null) {
                return Padding(
                  padding: EdgeInsets.only(
                    top: widget.topInset,
                    bottom: DeskGeometry.bottomReserve,
                  ),
                  child: widget.emptyState,
                );
              }
              return SingleChildScrollView(
                controller: _scroll,
                physics: _dragId == null
                    ? const AlwaysScrollableScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: widget.topInset + context.space(12),
                  bottom: DeskGeometry.bottomReserve - context.space(40),
                ),
                child: SizedBox(
                  key: _board,
                  height: layout.height,
                  width: width,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final w in windows)
                        if (w.id != _dragId)
                          _tile(w, layout.rects[w.id]!, width),
                      // The dragged widget follows the finger, above the others.
                      for (final w in windows)
                        if (w.id == _dragId)
                          _tile(w, layout.rects[w.id]!, width),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (ends.isEmpty)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(child: DeskDock(controller: c, compact: true)),
          )
        else
          // One row along the bottom: the dock in the room left over, then
          // the switch and the call button, a compact window's 16 from the
          // edges and 8 apart.
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Row(
              key: const ValueKey('desk-controls-row'),
              children: [
                Expanded(
                  child: Center(child: DeskDock(controller: c, compact: true)),
                ),
                for (final w in ends) ...[SizedBox(width: context.space(8)), w],
              ],
            ),
          ),
        Positioned.fill(
          bottom: 84,
          top: widget.topInset,
          child: IgnorePointer(
            ignoring: !c.pinnedOpen,
            child: AnimatedSlide(
              offset: Offset(0, c.pinnedOpen ? 0 : .08),
              duration: context.motion(380),
              curve: context.motionCurve,
              child: AnimatedOpacity(
                opacity: c.pinnedOpen ? 1 : 0,
                duration: context.motion(260),
                child: c.pinnedOpen || c.state.pins.isNotEmpty
                    ? PinnedDesk(controller: c, preview: widget.pinPreview)
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        if (c.error != null && !c.loaded)
          Positioned(
            top: widget.topInset + 8,
            right: 12,
            child: Chip(
              avatar: Icon(
                AppIcons.cloudOff,
                size: context.iconSize(16),
                color: scheme.error,
              ),
              label: Text(context.l10n.deskUnavailable),
            ),
          ),
      ],
    );
  }

  Widget _tile(DeskWindow w, Rect rect, double width) {
    final dragging = w.id == _dragId;
    final (shape, size) = _look(w);
    final at = dragging ? _finger - _grab : rect.topLeft;
    return AnimatedPositioned(
      key: ValueKey(w.id),
      duration: dragging ? Duration.zero : _motion,
      curve: _curve,
      left: at.dx,
      top: at.dy,
      width: rect.width,
      height: rect.height,
      child: GestureDetector(
        onTap: () => _openFull(w),
        onLongPressStart: (d) => _dragStart(w, d, rect),
        onLongPressMoveUpdate: (d) => _dragMove(d, width),
        onLongPressEnd: (_) => _dragEnd(),
        onLongPressCancel: () {
          if (_dragId != null) _dragEnd();
        },
        child: AnimatedScale(
          scale: dragging ? 1.06 : 1,
          duration: context.motion(160),
          child: CompactWidgetTile(
            window: w,
            shape: shape,
            size: size,
            lifted: dragging,
            fresh: _fresh.contains(w.id),
            onMenu: () => _menu(w),
            child: FrontendPresentation(
              display: FrontendDisplay.compact,
              shape: shape,
              size: size,
              title: w.label,
              accent: ToolAvatar.schemeFor(
                w.tool,
                Theme.of(context).brightness,
              ).primary,
              onHint: (hint) {
                if (_hints[w.id] != hint && mounted) {
                  setState(() => _hints[w.id] = hint);
                }
              },
              onExpand: () => _openFull(w),
              child: KeyedSubtree(
                key: ValueKey('compact-${w.id}'),
                child: Builder(
                  builder: (context) => widget.windowContent(context, w),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

