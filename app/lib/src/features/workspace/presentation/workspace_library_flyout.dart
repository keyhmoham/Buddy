import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../design/customization/props/layout_props.dart';
import '../../../design/theme/style_context.dart';

/// The library card that floats over the chat from the space bar.
///
/// It keeps the pane's width. It fades and scales from the bar button,
/// and tapping the chat behind it closes it.
class SpaceLibraryFlyout extends StatefulWidget {
  const SpaceLibraryFlyout({
    super.key,
    required this.open,
    required this.onDismiss,
    required this.builder,
    this.top = 0,
  });

  final bool open;
  final VoidCallback onDismiss;
  final WidgetBuilder builder;
  final double top;

  @override
  State<SpaceLibraryFlyout> createState() => _SpaceLibraryFlyoutState();
}

class _SpaceLibraryFlyoutState extends State<SpaceLibraryFlyout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  bool _present = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this);
    final curve = CurvedAnimation(
      parent: _motion,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fade = curve;
    _scale = Tween<double>(begin: 0.94, end: 1).animate(curve);
    if (widget.open) {
      _present = true;
      _motion.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.duration = context.motion(220);
  }

  @override
  void didUpdateWidget(SpaceLibraryFlyout old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) {
      _present = true;
      _motion.forward();
    } else if (!widget.open && old.open) {
      _motion.reverse().whenComplete(() {
        if (mounted && !widget.open) setState(() => _present = false);
      });
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_present) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: widget.top),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            context.style(LayoutProps.listWidth),
            math.max(280.0, constraints.maxWidth - 24),
          );
          return Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: _fade,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onDismiss,
                    child: const ColoredBox(color: Color(0x14000000)),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 12,
                top: 8,
                bottom: 12,
                width: width,
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(
                    alignment: AlignmentDirectional.topStart.resolve(
                      Directionality.of(context),
                    ),
                    scale: _scale,
                    child: GestureDetector(
                      onTap: () {},
                      child: widget.builder(context),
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
}
