import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../theme/style_context.dart';
import 'page_metrics.dart';

/// Something that scrolls between parts that stay: a [top] (title, search,
/// tabs) and a [bottom] (the main button, a field to write in).
///
/// * The content is cut a clear [gap] away from what stays, never right at the
///   edge of a field or a button.
/// * A part that stays is flat while nothing is under it, and lies on
///   `palette.lifted` while content is. That is the "lift on scroll"
///   of Material 3, which `PageAppBar` does by itself.
///
/// This is the only place that draws such an edge, see docs/design-rules.md.
class ScrollEdges extends StatefulWidget {
  const ScrollEdges({
    super.key,
    this.top,
    required this.child,
    this.bottom,
    this.inset = EdgeInsets.zero,
    this.hug = false,
    this.depth = 0,
  });

  final Widget? top;

  /// Scrolls by itself. The space at its sides is its own.
  final Widget child;
  final Widget? bottom;

  /// Around [top] and [bottom], inside their surface: the lifted surface goes
  /// from side to side.
  final EdgeInsets inset;

  /// As high as the content, for a panel that hugs a short list.
  final bool hug;

  /// How many scrollables the content lies in below this widget: 1 for the
  /// lists of a `TabBarView`.
  final int depth;

  /// Between a part that stays and where the content is cut.
  static double gap(BuildContext context) => context.metrics.barBottom;

  /// How long a part takes to lift; the same as the app bar's.
  static const _lift = kThemeChangeDuration;

  @override
  State<ScrollEdges> createState() => _ScrollEdgesState();
}

class _ScrollEdgesState extends State<ScrollEdges> {
  bool _above = false, _below = false;

  /// The list that was heard last.
  BuildContext? _list;

  @override
  void didUpdateWidget(ScrollEdges old) {
    super.didUpdateWidget(old);
    // A list may have made way for a message, which has nothing to scroll.
    if (_above || _below) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !(_list?.mounted ?? false)) _set(above: false, below: false);
      });
    }
  }

  void _set({required bool above, required bool below}) {
    if (above == _above && below == _below) return;
    setState(() {
      _above = above;
      _below = below;
    });
  }

  bool _heard(int depth, ScrollMetrics metrics, BuildContext? list) {
    if (depth != widget.depth || metrics.axis != Axis.vertical) return false;
    _list = list;
    final before = metrics.extentBefore > 0, after = metrics.extentAfter > 0;
    // A chat starts at its end.
    final turned = metrics.axisDirection == AxisDirection.up;
    _set(above: turned ? after : before, below: turned ? before : after);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final gap = ScrollEdges.gap(context), inset = widget.inset;
    // The first tells of content that came or went, the second of scrolling.
    final content = NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _heard(n.depth, n.metrics, n.context),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _heard(n.depth, n.metrics, n.context),
        child: widget.child,
      ),
    );
    return Column(
      mainAxisSize: widget.hug ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.top case final top?)
          _Edge(
            lifted: _above,
            padding: inset.copyWith(bottom: gap),
            child: top,
          ),
        Flexible(fit: widget.hug ? FlexFit.loose : FlexFit.tight, child: content),
        if (widget.bottom case final bottom?)
          _Edge(
            lifted: _below,
            padding: inset.copyWith(top: gap),
            child: bottom,
          ),
      ],
    );
  }
}

/// The surface of a part that stays.
class _Edge extends StatelessWidget {
  const _Edge({required this.lifted, required this.padding, required this.child});
  final bool lifted;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surface = context.palette.lifted;
    return AnimatedContainer(
      duration: context.motion(ScrollEdges._lift.inMilliseconds),
      curve: Curves.fastOutSlowIn,
      color: lifted ? surface : surface.withValues(alpha: 0),
      padding: padding,
      child: child,
    );
  }
}
