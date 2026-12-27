import 'package:flutter/material.dart';

import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/chat_parts.dart';

/// Marks the message a search led to: a tint that fades.
class Flash extends StatelessWidget {
  const Flash({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .28, end: 0),
    duration: context.motion(2200),
    curve: Curves.easeInCubic,
    child: child,
    builder: (context, a, child) => DecoratedBox(
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: a),
        shape: context.style.shapeOf(context.corners(16)),
      ),
      child: child,
    ),
  );
}

/// Who decides where a conversation stands when its extent changes.
abstract interface class ChatScrollHost {
  /// The offset to stand at, or null to leave it as it is.
  double? instantOffset({
    required double oldPixels,
    required double oldMax,
    required double minExtent,
    required double maxExtent,
    required bool userDragging,
    required bool firstLayout,
  });

  /// The offset was corrected during layout.
  void noteInstantCorrection();
}

class ChatScrollController extends ScrollController {
  ChatScrollController(this.host);

  final ChatScrollHost host;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _ChatScrollPosition(
      physics: physics,
      context: context,
      oldPosition: oldPosition,
      host: host,
    );
  }
}

/// Scroll position that places loaded messages before the first paint.
///
/// The default list starts at offset 0 and then animates toward the latest
/// message once the extent is known. This corrects the offset during layout
/// instead, so the thread is already where it belongs when it appears.
class _ChatScrollPosition extends ScrollPositionWithSingleContext {
  _ChatScrollPosition({
    required super.physics,
    required super.context,
    required this.host,
    super.oldPosition,
  }) : super(initialPixels: 0);

  final ChatScrollHost host;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final oldPixels = hasPixels ? pixels : 0.0;
    final firstLayout = !hasContentDimensions;
    final oldMax = hasContentDimensions
        ? this.maxScrollExtent
        : maxScrollExtent;
    final accepted = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    final target = host.instantOffset(
      oldPixels: oldPixels,
      oldMax: oldMax,
      minExtent: minScrollExtent,
      maxExtent: maxScrollExtent,
      userDragging: activity is DragScrollActivity,
      firstLayout: firstLayout,
    );
    if (target == null) return accepted;
    final next = target.clamp(minScrollExtent, maxScrollExtent);
    if ((pixels - next).abs() <= 0.5) return accepted;
    if (activity is! IdleScrollActivity && activity is! DragScrollActivity) {
      goIdle();
    }
    correctPixels(next);
    host.noteInstantCorrection();
    return false;
  }
}

/// The messages, resting on the message bar while there are too few to scroll.
class ChatList extends ListView {
  ChatList({super.key, 
    required this.atEnd,
    super.controller,
    super.cacheExtent,
    super.padding,
    super.children,
  });
  final bool atEnd;

  @override
  List<Widget> buildSlivers(BuildContext context) => [
    for (final sliver in super.buildSlivers(context))
      atEnd ? SliverRestAtEnd(child: sliver) : sliver,
  ];
}
