import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'app_sheet.dart';
import 'scroll_edges.dart';

/// What a panel shows: its [top] (title, search, tabs), the [body] that
/// scrolls, and at the [bottom] the one thing it is for.
///
/// In a bottom sheet the [top] scrolls away with the [body], so on a small
/// screen, or over the keyboard, the content has the height and not the parts
/// around it. It goes no further than the content needs: with a short list
/// nothing moves. In a dialog or a docked panel there is room, and the [top]
/// stays. What stays is an edge of [ScrollEdges], which also brings the space
/// between it and the [body].
///
/// The [body] scrolls by itself (a list, a grid, a scroll view) without a
/// controller of its own, or has nothing to scroll. It must be all that fills
/// the panel: for a sheet that hugs a short list, put the top in the list.
class SheetBody extends StatefulWidget {
  const SheetBody({
    super.key,
    required this.top,
    required this.body,
    this.bottom,
    this.inset = EdgeInsets.zero,
    this.depth = 0,
  });

  final Widget top;
  final Widget body;

  /// Always in reach: the main button, a field to write in. Keep it to that.
  final Widget? bottom;

  /// Around all three.
  final EdgeInsets inset;

  /// See [ScrollEdges.depth].
  final int depth;

  @override
  State<SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<SheetBody> {
  final _scroll = GlobalKey<NestedScrollViewState>();

  /// How much of the content does not fit while the whole top shows.
  double _hidden = 0;

  @override
  void didUpdateWidget(SheetBody old) {
    super.didUpdateWidget(old);
    // Other content, which tells its own size when it has one.
    if (old.body.key != widget.body.key) _hidden = 0;
  }

  bool _measure(ScrollMetricsNotification _) {
    final scroll = _scroll.currentState;
    if (scroll == null || !scroll.outerController.hasClients) return false;
    var hidden = 0.0;
    for (final list in scroll.innerController.positions) {
      if (list.hasContentDimensions) hidden = math.max(hidden, list.maxScrollExtent);
    }
    hidden += scroll.outerController.offset;
    if ((hidden - _hidden).abs() > .5) setState(() => _hidden = hidden);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final inset = widget.inset, scrolls = AppSheetScope.inBottomSheetOf(context);
    final body = Padding(
      padding: inset.copyWith(top: 0, bottom: widget.bottom == null ? null : 0),
      child: widget.body,
    );
    return ScrollEdges(
      inset: inset,
      top: scrolls ? null : widget.top,
      bottom: widget.bottom,
      // In a sheet the body lies in the scroll that takes the top away.
      depth: widget.depth + (scrolls ? 1 : 0),
      child: scrolls
          ? NotificationListener<ScrollMetricsNotification>(
              onNotification: _measure,
              child: NestedScrollView(
                key: _scroll,
                headerSliverBuilder: (context, _) => [
                  _SliverTop(
                    hidden: _hidden,
                    child: Padding(
                      padding: inset.copyWith(bottom: ScrollEdges.gap(context)),
                      child: widget.top,
                    ),
                  ),
                ],
                body: body,
              ),
            )
          : body,
    );
  }
}

/// A box that scrolls away by [hidden] at most.
class _SliverTop extends SingleChildRenderObjectWidget {
  const _SliverTop({required this.hidden, required super.child});
  final double hidden;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSliverTop(hidden);

  @override
  void updateRenderObject(BuildContext context, _RenderSliverTop renderObject) => renderObject.hidden = hidden;
}

class _RenderSliverTop extends RenderSliverSingleBoxAdapter {
  _RenderSliverTop(this._hidden);

  /// The least a body that does not scroll (a message, a spinner) is left with.
  static const _leastBody = 160.0;

  double _hidden;
  set hidden(double value) {
    if (_hidden == value) return;
    _hidden = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final height = child!.size.height;
    final squeezed = height + _leastBody - constraints.viewportMainAxisExtent;
    final scrolls = math.max(_hidden, squeezed).clamp(0.0, height);
    final shown = (height - constraints.scrollOffset).clamp(0.0, constraints.remainingPaintExtent);
    geometry = SliverGeometry(
      scrollExtent: scrolls,
      paintExtent: shown,
      maxPaintExtent: height,
      hitTestExtent: shown,
      hasVisualOverflow: height > constraints.remainingPaintExtent || constraints.scrollOffset > 0,
    );
    (child!.parentData! as SliverPhysicalParentData).paintOffset = Offset(0, -constraints.scrollOffset);
  }
}
