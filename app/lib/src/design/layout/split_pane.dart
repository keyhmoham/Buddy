import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../tokens/design_palette.dart';
import 'pane_layout.dart';
import 'split_seam.dart';

/// Two panes side by side — a flexible [main] and a [side] with a width the
/// person controls — joined by one standard handle on their shared line.
///
/// The handle sits centered vertically on the line. Drag it, or focus it and
/// use the arrow keys, to resize the side pane; double-click resets it. With
/// [swappable] it carries a button that trades the panes' places, and with
/// [collapsible] a button that hides the side pane so [main] takes its
/// space (a small tab on the same edge brings it back).
///
/// The panes stay mounted (and keep their state) while they are resized,
/// swapped or hidden.
class SplitPane extends StatefulWidget {
  const SplitPane({
    super.key,
    required this.main,
    required this.side,
    required this.storageKey,
    required this.defaultSideWidth,
    this.sideLabel = 'panel',
    this.minSideWidth = 200,
    this.minMainWidth = 360,
    this.sideLeading = false,
    this.swappable = false,
    this.collapsible = false,
    this.layout,
  });

  /// The pane that takes whatever the side pane leaves.
  final Widget main;

  /// The pane with the adjustable width. Give it no width of its own.
  final Widget side;

  /// Names this pair in [PaneLayout]; its width, side and visibility are
  /// remembered under it.
  final String storageKey;

  /// The side pane's width until the person resizes it, for a row [total]
  /// logical pixels wide.
  final double Function(double total) defaultSideWidth;

  /// What the side pane is called in tooltips and by a screen reader
  /// ("desk", "feed", "chats list").
  final String sideLabel;

  final double minSideWidth;
  final double minMainWidth;

  /// Whether the side pane starts at the leading edge (a list or feed) or the
  /// trailing one (a desk), before any swap.
  final bool sideLeading;

  /// Adds the button that swaps the two panes.
  final bool swappable;

  /// Adds the buttons that hide and show the side pane.
  final bool collapsible;

  /// Where the arrangement is kept; the device store unless a test passes one.
  final PaneLayout? layout;

  @override
  State<SplitPane> createState() => SplitPaneState();
}

class SplitPaneState extends State<SplitPane> {
  /// The handle's grab area, centered on the 1dp line between the panes.
  static const double _grab = 13;
  static const double _line = 1;
  static const double keyStep = 16;

  PaneLayout get _layout => widget.layout ?? PaneLayout.instance;

  /// Where the width is while a drag is under way, before it is clamped.
  double _dragWidth = 0;

  /// Whether the pointer or the focus is on the line. The app's own design
  /// shows the grip and its buttons only then; a tap on the line shows them
  /// where there is no pointer.
  bool _near = false;

  void _setNear(bool value) {
    if (mounted && _near != value) setState(() => _near = value);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_layout.load());
  }

  double _maxSide(double total) =>
      math.max(widget.minSideWidth, total - widget.minMainWidth - _line);

  double _sideWidth(double total) {
    final wanted =
        _layout.width(_widthKey) ?? widget.defaultSideWidth(total);
    return wanted.clamp(widget.minSideWidth, _maxSide(total)).toDouble();
  }

  String get _widthKey => '${widget.storageKey}.width';

  void _setWidth(double total, double value, {bool save = false}) {
    _layout.setWidth(
      _widthKey,
      value.clamp(widget.minSideWidth, _maxSide(total)).roundToDouble(),
      save: save,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _layout,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final total = box.maxWidth;
        final hidden = widget.collapsible && _layout.hidden(widget.storageKey);
        final swapped = widget.swappable && _layout.swapped(widget.storageKey);
        final leading = widget.sideLeading != swapped;
        // A hidden pane is still laid out at the width it will come back at,
        // so its content never squeezes while it is away.
        final side = _sideWidth(total);
        final quiet = context.flatDesign && !_near;

        // Both panes are always children of one Stack, in a fixed order, so
        // moving or hiding either keeps its State.
        return Stack(
          fit: StackFit.expand,
          children: [
            PositionedDirectional(
              key: const ValueKey('split-main'),
              top: 0,
              bottom: 0,
              start: leading && !hidden ? side + _line : 0,
              end: !leading && !hidden ? side + _line : 0,
              child: widget.main,
            ),
            PositionedDirectional(
              key: const ValueKey('split-side'),
              top: 0,
              bottom: 0,
              start: leading ? 0 : null,
              end: leading ? null : 0,
              width: hidden ? 0 : side,
              child: ExcludeFocus(
                excluding: hidden,
                child: Visibility(
                  visible: !hidden,
                  maintainState: true,
                  child: OverflowBox(
                    alignment: leading
                        ? AlignmentDirectional.centerStart
                        : AlignmentDirectional.centerEnd,
                    minWidth: side,
                    maxWidth: side,
                    child: SizedBox(width: side, child: widget.side),
                  ),
                ),
              ),
            ),
            if (hidden)
              RevealTab(
                key: const ValueKey('split-reveal'),
                leading: leading,
                label: widget.sideLabel,
                onPressed: () => _layout.setFlag(
                  '${widget.storageKey}.hidden',
                  false,
                ),
              )
            else
              PositionedDirectional(
                key: const ValueKey('split-handle'),
                top: 0,
                bottom: 0,
                start: leading
                    ? side + _line / 2 - _grab / 2
                    : total - side - _line / 2 - _grab / 2,
                width: _grab,
                child: Seam(
                  quiet: quiet,
                  onNear: _setNear,
                  onTap: () => _setNear(!_near),
                  label: widget.sideLabel,
                  value: side,
                  sideLeading: leading,
                  onDragStart: () => _dragWidth = _sideWidth(total),
                  onDrag: (dx) {
                    _dragWidth += leading ? dx : -dx;
                    _setWidth(total, _dragWidth);
                  },
                  onDragEnd: () => _layout.save(),
                  onNudge: (delta) => _setWidth(
                    total,
                    _sideWidth(total) + delta,
                    save: true,
                  ),
                  onReset: () => _layout.setWidth(_widthKey, null),
                ),
              ),
            if (!hidden && (widget.swappable || widget.collapsible))
              PositionedDirectional(
                key: const ValueKey('split-actions'),
                top: 0,
                bottom: 0,
                start: leading
                    ? side + _line / 2 - SeamButton.size / 2
                    : total - side - _line / 2 - SeamButton.size / 2,
                width: SeamButton.size,
                child: IgnorePointer(
                  ignoring: quiet,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: quiet ? 0 : 1,
                    child: Center(
                      child: MouseRegion(
                        hitTestBehavior: HitTestBehavior.deferToChild,
                        onEnter: (_) => _setNear(true),
                        onExit: (_) => _setNear(false),
                        child: SeamActions(
                          sideLeading: leading,
                          label: widget.sideLabel,
                          onHide: widget.collapsible
                              ? () {
                                  _near = false;
                                  _layout.setFlag(
                                    '${widget.storageKey}.hidden',
                                    true,
                                  );
                                }
                              : null,
                          onSwap: widget.swappable
                              ? () => _layout.setFlag(
                                  '${widget.storageKey}.swapped',
                                  !swapped,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

