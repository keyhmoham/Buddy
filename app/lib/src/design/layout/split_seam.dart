import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/theme_surface.dart';

/// The handle on the line between two panes: a hairline with a grip pill
/// centered vertically on it.
class Seam extends StatefulWidget {
  /// How far an arrow key moves it.
  static const double keyStep = 16;

  const Seam({super.key, 
    required this.quiet,
    required this.onNear,
    required this.onTap,
    required this.label,
    required this.value,
    required this.sideLeading,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.onNudge,
    required this.onReset,
  });

  /// Only the line, without its grip.
  final bool quiet;
  final ValueChanged<bool> onNear;
  final VoidCallback onTap;
  final String label;
  final double value;

  /// Whether the side pane is on the leading edge of the handle.
  final bool sideLeading;
  final VoidCallback onDragStart;

  /// Logical-pixel movement to the right since the last call.
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;

  /// A keyboard step: positive widens the side pane.
  final ValueChanged<double> onNudge;
  final VoidCallback onReset;

  @override
  State<Seam> createState() => _SeamState();
}

class _SeamState extends State<Seam> {
  bool _hover = false;
  bool _dragging = false;
  bool _focused = false;

  bool get _active => _hover || _dragging || _focused;

  /// +1 when the text direction runs left to right, -1 otherwise.
  double _sign(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final sign = _sign(context);
    final towardTrailing = event.logicalKey == LogicalKeyboardKey.arrowRight
        ? sign
        : event.logicalKey == LogicalKeyboardKey.arrowLeft
        ? -sign
        : 0.0;
    if (towardTrailing == 0) return KeyEventResult.ignored;
    // Moving the line toward the trailing edge widens a leading pane and
    // narrows a trailing one.
    final widen = widget.sideLeading ? towardTrailing : -towardTrailing;
    widget.onNudge(widen * Seam.keyStep);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sign = _sign(context);
    return Semantics(
      container: true,
      label: context.l10n.resize(widget.label),
      value: '${widget.value.round()}',
      increasedValue: '${(widget.value + Seam.keyStep).round()}',
      decreasedValue: '${(widget.value - Seam.keyStep).round()}',
      onIncrease: () => widget.onNudge(Seam.keyStep),
      onDecrease: () => widget.onNudge(-Seam.keyStep),
      child: Focus(
        onKeyEvent: _onKey,
        onFocusChange: (value) {
          setState(() => _focused = value);
          widget.onNear(value);
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) {
            setState(() => _hover = true);
            widget.onNear(true);
          },
          onExit: (_) {
            setState(() => _hover = false);
            if (!_dragging) widget.onNear(false);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // The line follows the pointer from the first pixel, not from
            // after the drag slop.
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (_) {
              setState(() => _dragging = true);
              widget.onDragStart();
            },
            onHorizontalDragUpdate: (details) =>
                widget.onDrag(details.delta.dx * sign),
            onHorizontalDragEnd: (_) {
              setState(() => _dragging = false);
              widget.onDragEnd();
            },
            onHorizontalDragCancel: () {
              if (!_dragging) return;
              setState(() => _dragging = false);
              widget.onDragEnd();
            },
            onTap: widget.onTap,
            onDoubleTap: widget.onReset,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The line itself: a hairline at rest, accented when held.
                AnimatedContainer(
                  duration: context.motion(120),
                  width: _active ? 3 : 1,
                  color: _active
                      ? scheme.primary.withValues(alpha: _dragging ? .9 : .6)
                      : context.palette.paneLine,
                ),
                // The grip, dead center on the line.
                if (!widget.quiet || _active)
                  AnimatedContainer(
                  duration: context.motion(120),
                  width: 5,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: context.corners(3),
                    color: _active
                        ? scheme.primary
                        : scheme.onSurfaceVariant.withValues(alpha: .38),
                    border: Border.all(
                      color: scheme.surface.withValues(alpha: .9),
                      width: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small round button that rides on the handle.
class SeamButton extends StatelessWidget {
  static const double size = 24;

  const SeamButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.surfaceColor(SurfaceRole.overlay),
        shape: CircleBorder(side: context.surfaceEdge(SurfaceRole.overlay)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: context.iconSize(16), color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// The hide and swap buttons, stacked above and below the grip so the grip
/// itself stays centered on the line.
class SeamActions extends StatelessWidget {
  const SeamActions({super.key, 
    required this.sideLeading,
    required this.label,
    this.onHide,
    this.onSwap,
  });

  final bool sideLeading;
  final String label;
  final VoidCallback? onHide;
  final VoidCallback? onSwap;

  /// Distance from the line's middle to a button's middle: clear of the grip.
  static const double _offset = 44;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final hide = onHide;
    final swap = onSwap;
    return SizedBox(
      width: SeamButton.size,
      height: _offset * 2 + SeamButton.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (hide != null)
            Positioned(
              top: 0,
              child: SeamButton(
                key: const ValueKey('split-hide'),
                tooltip: context.l10n.hideLabel2(label),
                // Points the way the pane goes: toward its own edge.
                icon: sideLeading == !rtl
                    ? AppIcons.chevronBack
                    : AppIcons.chevronForward,
                onPressed: hide,
              ),
            ),
          if (swap != null)
            Positioned(
              bottom: 0,
              child: SeamButton(
                key: const ValueKey('split-swap'),
                tooltip: context.l10n.swapSides,
                icon: AppIcons.arrowLeftRight,
                onPressed: swap,
              ),
            ),
        ],
      ),
    );
  }
}

/// What stays at the edge when the side pane is hidden: a small tab,
/// centered vertically where the handle was, that brings the pane back.
class RevealTab extends StatelessWidget {
  const RevealTab({
    super.key,
    required this.leading,
    required this.label,
    required this.onPressed,
  });

  final bool leading;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The tab hangs off the edge the pane left from.
    final radius = Radius.circular(context.corner(12));
    final shape = context.style.shapeOf(
      BorderRadiusDirectional.only(
        topEnd: leading ? radius : Radius.zero,
        bottomEnd: leading ? radius : Radius.zero,
        topStart: leading ? Radius.zero : radius,
        bottomStart: leading ? Radius.zero : radius,
      ).resolve(Directionality.of(context)),
      side: context.surfaceEdge(SurfaceRole.overlay),
    );
    return PositionedDirectional(
      top: 0,
      bottom: 0,
      start: leading ? 0 : null,
      end: leading ? null : 0,
      child: Center(
        child: Tooltip(
          message: context.l10n.showLabel2(label),
          child: Material(
            color: context.surfaceColor(SurfaceRole.overlay),
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('split-show'),
              onTap: onPressed,
              child: SizedBox(
                width: 20,
                height: 56,
                child: Icon(
                  // Points the way the pane will come back from.
                  leading == !rtl
                      ? AppIcons.chevronForward
                      : AppIcons.chevronBack,
                  size: context.iconSize(18),
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
