import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../desk/presentation/web_page_view.dart';
import 'space_computer.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/customization/app_style.dart';

/// The colors of a screen: the same in light and dark themes, as a real one.
abstract final class Screen {
  static const bezel = Color(0xFF1B1F25);
  static const bezelEdge = Color(0xFF2B3038);
  static const glass = Color(0xFF07090C);
  static const glassLit = Color(0xFF0D1117);
  static const text = Color(0x99E8ECEF);
}

Color computerStateColor(ComputerState s, [BuildContext? context]) =>
    switch (s) {
      ComputerState.awake =>
        context != null ? AppColors.successOf(context) : AppColors.success,
      ComputerState.failed =>
        context != null ? AppColors.dangerOf(context) : AppColors.danger,
      ComputerState.asleep =>
        context != null ? AppColors.warningOf(context) : AppColors.warning,
      ComputerState.none => context == null ? Colors.grey : context.palette.muted,
      _ => context != null ? AppColors.cyanOf(context) : AppColors.cyan,
    };

/// A small light saying what the computer is doing; it breathes while the
/// computer is on its way somewhere.
class ComputerStateLight extends StatefulWidget {
  const ComputerStateLight(this.state, {super.key, this.size = 8});
  final ComputerState state;
  final double size;

  @override
  State<ComputerStateLight> createState() => _ComputerStateLightState();
}

class _ComputerStateLightState extends State<ComputerStateLight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ComputerStateLight old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.state.changing) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = computerStateColor(widget.state);
    return FadeTransition(
      opacity: Tween(begin: .35, end: 1.0).animate(_pulse),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: .55), blurRadius: 6),
          ],
        ),
      ),
    );
  }
}

/// The computer's screen at the top of its tab, drawn as a monitor: the
/// desktop live (looked at, not driven) while it is awake, a dark screen
/// while it sleeps. Tapping it opens the computer.
class ComputerMonitor extends StatelessWidget {
  const ComputerMonitor({super.key, required this.computer, this.onOpen});

  final SpaceComputer computer;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final state = computer.state;
    return Semantics(
      button: onOpen != null,
      label: context.l10n.computerScreen(state.label),
      child: GestureDetector(
        onTap: onOpen,
        child: MouseRegion(
          cursor: onOpen == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: context.insets(const EdgeInsets.fromLTRB(6, 6, 6, 4)),
                decoration: ShapeDecoration(
                  color: Screen.bezel,
                  shape: context.style.shapeOf(context.corners(16), side: BorderSide(color: Screen.bezelEdge)),
                  shadows: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    CornerClip(
                      corners: context.corners(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: AnimatedSwitcher(
                          duration: context.motion(350),
                          child: _screenFor(state),
                        ),
                      ),
                    ),
                    SizedBox(height: context.space(4)),
                    ComputerStateLight(state, size: 4),
                  ],
                ),
              ),
              // The stand.
              Container(
                width: 30,
                height: 9,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF14171C), Color(0xFF2A2F37)],
                  ),
                ),
              ),
              Container(
                width: 72,
                height: 4,
                decoration: ShapeDecoration(
                  color: Screen.bezelEdge,
                  shape: context.style.shapeOf(context.corners(3)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _screenFor(ComputerState state) {
    if (state == ComputerState.awake) {
      return LiveDesktop(
        key: const ValueKey('live'),
        computer: computer,
        view: true,
      );
    }
    if (state.changing) {
      return BusyScreen(key: ValueKey(state), label: state.label);
    }
    return OffScreen(key: ValueKey(state), state: state);
  }
}

/// A screen that is off: dark glass with the room's reflection on it.
class OffScreen extends StatelessWidget {
  const OffScreen({super.key, required this.state, this.action});
  final ComputerState state;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final big = action != null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Screen.glassLit, Screen.glass],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The reflection.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1, -1),
                end: Alignment(.2, .4),
                colors: [
                  Color(0x14FFFFFF),
                  Color(0x05FFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: [0, .45, .46],
              ),
            ),
          ),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: context.insets(const EdgeInsets.all(12)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      state == ComputerState.failed
                          ? AppIcons.circleAlert
                          : AppIcons.power,
                      size: context.iconSize(big ? 40 : 22),
                      color: state == ComputerState.failed
                          ? AppColors.dangerOf(context).withValues(alpha: .7)
                          : const Color(0x40FFFFFF),
                    ),
                    SizedBox(height: big ? context.space(10) : context.space(5)),
                    Text(
                      state.label,
                      style: TextStyle(
                        color: Screen.text,
                        fontSize: big ? context.text.body : context.text.small,
                        fontWeight: context.weight(600),
                        letterSpacing: .2,
                      ),
                    ),
                    if (big) ...[
                      SizedBox(height: context.space(4)),
                      Text(
                        state == ComputerState.none
                            ? context.l10n.wakeItToStartItsDesktop
                            : context.l10n.itsFilesAreKeptWhileIt,
                        style: TextStyle(
                          color: const Color(0x66E8ECEF),
                          fontSize: context.text.label,
                        ),
                      ),
                      SizedBox(height: context.space(16)),
                      action!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A screen coming on (or going off): dark, with what is happening.
class BusyScreen extends StatelessWidget {
  const BusyScreen({super.key, required this.label, this.big = false});
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Screen.glass,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(12)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: big ? 28 : 18,
                height: big ? 28 : 18,
                child: CircularProgressIndicator(
                  strokeWidth: big ? 2.6 : 2,
                  color: AppColors.cyanOf(context),
                  backgroundColor: const Color(0x1AFFFFFF),
                ),
              ),
              SizedBox(height: big ? context.space(14) : context.space(7)),
              Text(
                label,
                style: TextStyle(
                  color: Screen.text,
                  fontSize: big ? context.text.label : context.text.small,
                  fontWeight: context.weight(600),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The desktop of an awake computer: asked for once (which starts it if it
/// is not running), then shown live. [view]: looked at only.
class LiveDesktop extends StatefulWidget {
  const LiveDesktop({
    super.key,
    required this.computer,
    this.view = false,
    this.generation = 0,
  });

  final SpaceComputer computer;
  final bool view;

  /// Changed to connect again.
  final int generation;

  @override
  State<LiveDesktop> createState() => _LiveDesktopState();
}

class _LiveDesktopState extends State<LiveDesktop> {
  late Future<ComputerDesktop> _desktop = widget.computer.desktop();

  @override
  void didUpdateWidget(LiveDesktop old) {
    super.didUpdateWidget(old);
    if (old.generation != widget.generation) {
      widget.computer.forgetDesktop();
      _desktop = widget.computer.desktop();
    }
  }

  void _retry() => setState(() {
    widget.computer.forgetDesktop();
    _desktop = widget.computer.desktop();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<ComputerDesktop>(
    future: _desktop,
    builder: (context, snap) {
      if (snap.hasError) {
        return _DesktopTrouble(
          big: !widget.view,
          message: widget.view
              ? context.l10n.liveViewUnavailable
              : context.l10n.theDesktopCouldNotStart(_reason(snap.error)),
          onRetry: _retry,
        );
      }
      final desktop = snap.data;
      if (desktop == null) {
        return BusyScreen(label: context.l10n.startingTheDesktop, big: !widget.view);
      }
      return ColoredBox(
        color: Screen.glass,
        child: WebPageView(
          key: ValueKey('${desktop.page}#${widget.view}#${widget.generation}'),
          service: widget.computer.service,
          page: desktop.viewer(view: widget.view),
          embed: 'computer',
          showStrip: false,
          interactive: !widget.view,
          claimGestures: !widget.view,
        ),
      );
    },
  );

  static String _reason(Object? e) {
    final text = '$e';
    return text.length > 180 ? '${text.substring(0, 180)}…' : text;
  }
}

class _DesktopTrouble extends StatelessWidget {
  const _DesktopTrouble({
    required this.message,
    required this.onRetry,
    this.big = false,
  });
  final String message;
  final VoidCallback onRetry;
  final bool big;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Screen.glass,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppIcons.monitorOff,
                size: context.iconSize(big ? 34 : 20),
                color: const Color(0x66FFFFFF),
              ),
              SizedBox(height: big ? context.space(10) : context.space(5)),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Screen.text,
                    fontSize: big ? context.text.label : context.text.small,
                  ),
                ),
              ),
              if (big) ...[
                SizedBox(height: context.space(14)),
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: Icon(AppIcons.refreshCw, size: context.iconSize(18)),
                  label: Text(context.l10n.tryAgain),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
