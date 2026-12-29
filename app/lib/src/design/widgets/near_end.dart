import 'package:flutter/widgets.dart';

/// Says when a list comes near its end: when to read its next page.
class NearEnd extends StatelessWidget {
  const NearEnd({
    super.key,
    required this.onNear,
    required this.child,
    this.within = 300,
    this.fill = false,
    this.axis = Axis.vertical,
  });

  /// Told again on every move near the end: it has to know itself whether
  /// there is more, and whether that is already on its way.
  final VoidCallback onNear;

  /// How much of the list is left when that starts.
  final double within;

  /// Also asks while the list is too short to scroll. A page that failed must
  /// then not be asked for again by [onNear], or it is asked for forever.
  final bool fill;

  /// Which way the list goes; one that goes the other way inside it is not looked at.
  final Axis axis;
  final Widget child;

  bool _look(ScrollMetrics at) {
    if (at.axis == axis && at.extentAfter < within) onNear();
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => fill && _look(n.metrics),
    child: NotificationListener<ScrollUpdateNotification>(onNotification: (n) => _look(n.metrics), child: child),
  );
}
