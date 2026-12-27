import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../domain/desk_board.dart';
import '../domain/desk_models.dart';
import 'board/board_geometry.dart';
import 'board/board_item_view.dart';
import 'board/board_painter.dart';
import 'board/board_toolbar.dart';
import 'card_window.dart';
import 'desk_controller.dart';

part 'free_desk/bars.dart';
part 'free_desk/board_items.dart';
part 'free_desk/gestures.dart';
part 'free_desk/making.dart';
part 'free_desk/selection.dart';
part 'free_desk/state.dart';
part 'free_desk/viewport.dart';

/// A desk pane at least as wide as a small tablet (600 logical pixels) shows
/// its windows as a free whiteboard rather than the grid of widgets.
const double freeDeskWidth = 600;

/// Where the world's origin sits inside the (large) box the canvas lays its
/// things out in, so that things at negative coordinates can still be hit.
const double _origin = 30000;

/// Room under the things for the bar of tools when the view is fitted.
const double _bottomBandWide = 84;

/// On a narrow board (a phone) the undo and zoom pills ride a row above the
/// bar of tools, so the band is two bars tall.
const double _bottomBandNarrow = 136;

/// Below this the bars of a board are stacked in two rows.
const double _narrowBoard = 600;

/// A narrow board's margin to the screen's edges, and the gap between its
/// controls and between its two rows (a compact window's 16 / 8).
const double _edge = 16, _gap = 8;

const double _minScale = .25, _maxScale = 3;

enum _Mode { none, pan, marquee, move, shape, arrow, pen }

/// The room's desk as a free whiteboard: its windows (tools' frontends, the
/// mini-apps) are cards that can be dragged and resized anywhere on an
/// endless canvas that pans and zooms, and beside them people and agents put
/// note cards, shapes, free text, arrows and pen drawings. Arrows stick to
/// notes, shapes, text and windows and follow them. Everything is kept on
/// the node, so agents (board_add, board_update, board_mindmap, desk_arrange)
/// and people work on the same board.
class FreeDesk extends StatefulWidget {
  const FreeDesk({
    super.key,
    required this.controller,
    required this.windowContent,
    required this.pinPreview,
    this.emptyState,
    this.topInset = 0,
    this.layoutSwitch,
    this.trailing,
  });

  final DeskController controller;

  /// A window's frontend.
  final Widget Function(BuildContext context, DeskWindow window) windowContent;

  /// A pinned window's frontend, for its preview.
  final Widget Function(DeskPin pin) pinPreview;

  /// Shown on an empty desk.
  final Widget? emptyState;

  /// Room at the top for something drawn over the desk.
  final double topInset;

  /// Drawn at the bottom right, beside the zoom: the shortcut back to the
  /// widget grid on a narrow desk.
  final Widget? layoutSwitch;

  /// Drawn after [layoutSwitch], at the right end of the same row: the
  /// host's own control (the assistant's call button).
  final Widget? trailing;

  @override
  State<FreeDesk> createState() => _FreeDeskState();
}

class _FreeDeskState extends _FreeDeskBase
    with
        _FreeDeskViewport,
        _FreeDeskBoardItems,
        _FreeDeskMaking,
        _FreeDeskGestures,
        _FreeDeskSelection,
        _FreeDeskBars {
  @override
  DeskController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(
      vsync: this,
    )..addListener(_glideStep);
    if (c.loaded) {
      _settled = true;
      _known = _ids();
    }
    c.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _glide.duration = context.motion(420);
  }

  @override
  void didUpdateWidget(FreeDesk old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _known = _ids();
    }
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    _glide.dispose();
    _keys.dispose();
    super.dispose();
  }

  // --- build --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        _viewport = box.biggest;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => c.reportViewport(box.biggest, free: true),
        );
        final items = _items;
        final windows = [
          for (final w in c.state.windows)
            if (!c.isMinimized(w.id)) w,
        ];
        final arrows = [
          for (final i in items)
            if (i.isArrow) i,
        ]..sort((a, b) => a.z.compareTo(b.z));
        final strokes = [
          for (final i in items)
            if (i.isStroke) i,
        ]..sort((a, b) => a.z.compareTo(b.z));
        final empty = windows.isEmpty && items.isEmpty;
        final preview = _preview();
        final topWindow = windows.isEmpty
            ? 0
            : windows.map((w) => w.z).reduce(math.max);
        return Focus(
          focusNode: _keys,
          onKeyEvent: _onKey,
          child: Listener(
            onPointerSignal: _onSignal,
            onPointerDown: (e) {
              _downAt = e.localPosition;
              if (_editing == null) _keys.requestFocus();
            },
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MouseRegion(
                      cursor: _cursor,
                      child: GestureDetector(
                        key: const ValueKey('board-canvas'),
                        behavior: HitTestBehavior.opaque,
                        onScaleStart: _onScaleStart,
                        onScaleUpdate: _onScaleUpdate,
                        onScaleEnd: _onScaleEnd,
                        onTapUp: _onBgTap,
                        child: CustomPaint(
                          painter: BoardGridPainter(
                            pan: _pan,
                            scale: _scale,
                            color: scheme.onSurface.withValues(alpha: .13),
                          ),
                          child: empty && widget.emptyState != null
                              ? Padding(
                                  padding: EdgeInsets.only(
                                    top: widget.topInset,
                                    bottom: _bottomBand,
                                  ),
                                  child: widget.emptyState,
                                )
                              : const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: BoardLinesPainter(
                          arrows: arrows,
                          resolve: _target,
                          scheme: scheme,
                          selected: _selected,
                          pan: _pan,
                          scale: _scale,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: _tool != BoardTool.select,
                      child: _world(items, windows, topWindow),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: BoardInkPainter(
                          strokes: strokes,
                          preview: preview,
                          scheme: scheme,
                          selected: _selected,
                          pan: _pan,
                          scale: _scale,
                        ),
                      ),
                    ),
                  ),
                  ..._chrome(scheme),
                  _bars(context, windows),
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
              ),
            ),
          ),
        );
      },
    );
  }

  BoardPreview? _preview() {
    switch (_mode) {
      case _Mode.marquee:
        return BoardPreview(marquee: Rect.fromPoints(_anchor, _cursorAt));
      case _Mode.shape:
        return BoardPreview(
          shapeRect: Rect.fromPoints(_anchor, _cursorAt),
          shapeKind: _shape,
          color: _colorFor(DeskItemKind.shape),
        );
      case _Mode.arrow:
        final from = _arrowFrom;
        if (from == null) return null;
        final start = c.endPoint(from) ?? _anchor;
        return BoardPreview(
          arrowFrom: start,
          arrowTo: _cursorAt,
          snap: _snap,
          color: _colorFor(DeskItemKind.arrow),
        );
      case _Mode.pen:
        return BoardPreview(
          penPoints: _pen,
          color: _colorFor(DeskItemKind.stroke),
        );
      default:
        return null;
    }
  }

  /// The boxes and windows, laid out in world coordinates under one transform.
  Widget _world(List<DeskItem> items, List<DeskWindow> windows, int topWindow) {
    final entries = <(int, Widget)>[
      for (final i in items)
        if (i.isBox) (i.z, _boxItem(i)),
      for (final w in windows) (w.z, _window(w, w.z == topWindow)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: 0,
      minHeight: 0,
      maxWidth: _origin * 2,
      maxHeight: _origin * 2,
      child: Transform(
        transform: Matrix4.identity()
          ..translateByDouble(
            _pan.dx - _origin * _scale,
            _pan.dy - _origin * _scale,
            0,
            1,
          )
          ..scaleByDouble(_scale, _scale, 1, 1),
        child: SizedBox(
          width: _origin * 2,
          height: _origin * 2,
          child: Stack(
            clipBehavior: Clip.none,
            children: [for (final e in entries) e.$2],
          ),
        ),
      ),
    );
  }

  Widget _boxItem(DeskItem it) {
    final editing = _editing == it.id;
    final view = BoardItemView(
      key: ValueKey('view-${it.id}'),
      item: it,
      editing: editing,
      onEditDone: (t) => unawaited(_finishEdit(it.id, t)),
    );
    return Positioned(
      key: ValueKey('item-${it.id}'),
      left: it.rect.left + _origin,
      top: it.rect.top + _origin,
      width: it.rect.width,
      height: it.rect.height,
      child: editing
          ? view
          // Selecting takes the pointer-down itself: a gesture detector that
          // also listens for a double tap would wait out the double-tap time.
          : Listener(
              onPointerDown: (_) => _tapItem(it),
              child: MouseRegion(
                cursor: SystemMouseCursors.move,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // Follows the pointer from the first pixel, not after the slop.
                  dragStartBehavior: DragStartBehavior.down,
                  onDoubleTap: it.editable
                      ? () => setState(() {
                          _selected
                            ..clear()
                            ..add(it.id);
                          _editing = it.id;
                        })
                      : null,
                  onPanStart: (_) => _itemDragStart(it),
                  onPanUpdate: (d) => _itemDragUpdate(d.delta),
                  onPanEnd: (_) => _endMove(),
                  onPanCancel: _endMove,
                  child: view,
                ),
              ),
            ),
    );
  }

  Widget _window(DeskWindow w, bool front) {
    final rect = _windowRect(w);
    return Positioned(
      key: ValueKey('window-${w.id}'),
      left: rect.left + _origin,
      top: rect.top + _origin,
      width: rect.width,
      height: rect.height,
      child: CardWindow(
        window: w,
        chromeOverlayTooltip: false,
        front: front,
        pinned: c.isPinned(w),
        showMaximize: false,
        onRaise: () => c.raise(w.id),
        onDragStart: () {
          c.beginInteraction();
          setState(() => _liveWindows[w.id] = rect);
        },
        onDrag: (d) => setState(() {
          _liveWindows[w.id] = (_liveWindows[w.id] ?? rect).shift(d);
        }),
        onDragEnd: () => unawaited(_commitWindow(w.id)),
        onResize: (d) => setState(() {
          final r = _liveWindows[w.id] ?? rect;
          _liveWindows[w.id] = Rect.fromLTWH(
            r.left,
            r.top,
            math.max(DeskGeometry.minW, r.width + d.dx),
            math.max(DeskGeometry.minH, r.height + d.dy),
          );
        }),
        onResizeEnd: () => unawaited(_commitWindow(w.id)),
        onClose: () => c.close(w.id),
        onPin: () => c.togglePin(w),
        onMinimize: () => c.minimize(w.id),
        child: KeyedSubtree(
          key: ValueKey('content-${w.id}'),
          child: widget.windowContent(context, w),
        ),
      ),
    );
  }
}
