import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import 'computer_monitor.dart';
import 'space_computer.dart';

/// The computer's desktop, live and driven: in a desk card window, a
/// bottom sheet (with [onClose]) or full screen. While it is shown the
/// computer counts as in use; asleep, it offers to wake it.
class ComputerSession extends StatefulWidget {
  const ComputerSession({
    super.key,
    required this.service,
    required this.spaceId,
    this.onClose,
    this.fullScreen = false,
  });

  final BuddyService service;
  final String spaceId;

  /// Closes the sheet or screen it is in; a card window has its own.
  final VoidCallback? onClose;
  final bool fullScreen;

  @override
  State<ComputerSession> createState() => _ComputerSessionState();
}

class _ComputerSessionState extends State<ComputerSession> {
  late final SpaceComputer _computer = SpaceComputer.of(
    widget.service,
    widget.spaceId,
  );
  Timer? _keepAlive;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _computer.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _keepAlive?.cancel();
    _computer.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final awake = _computer.state == ComputerState.awake;
    if (awake && _keepAlive == null) {
      unawaited(_computer.keepAlive());
      _keepAlive = Timer.periodic(
        const Duration(seconds: 45),
        (_) => _computer.keepAlive(),
      );
    } else if (!awake) {
      _keepAlive?.cancel();
      _keepAlive = null;
    }
    if (mounted) setState(() {});
  }

  Future<void> _wake() async {
    try {
      await _computer.wake();
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.theComputerDidNotWake(e));
    }
  }

  void _reconnect() => setState(() => _generation++);

  void _fullScreen() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (route) => Scaffold(
        backgroundColor: Screen.glass,
        body: SafeArea(
          child: ComputerSession(
            service: widget.service,
            spaceId: widget.spaceId,
            fullScreen: true,
            onClose: () => Navigator.of(route).pop(),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = _computer.state;
    final Widget screen;
    if (!_computer.loaded) {
      screen = BusyScreen(label: context.l10n.connecting, big: true);
    } else if (state == ComputerState.awake) {
      screen = LiveDesktop(computer: _computer, generation: _generation);
    } else if (state.changing) {
      screen = BusyScreen(key: ValueKey(state), label: state.label, big: true);
    } else {
      screen = OffScreen(
        key: ValueKey(state),
        state: state,
        action: FilledButton.icon(
          onPressed: _wake,
          icon: Icon(AppIcons.power, size: context.iconSize(18)),
          label: Text(context.l10n.wakeUp),
        ),
      );
    }
    return ColoredBox(
      color: Screen.glass,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SessionBar(
            state: state,
            showTitle: widget.onClose != null,
            onReconnect: state == ComputerState.awake ? _reconnect : null,
            onFullScreen: widget.fullScreen ? null : _fullScreen,
            onClose: widget.onClose,
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: context.motion(300),
              child: KeyedSubtree(
                key: ValueKey(state == ComputerState.awake),
                child: screen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The session's slim bar: what the computer is doing and the view's
/// controls. In a sheet it also names the computer and closes it.
class _SessionBar extends StatelessWidget {
  const _SessionBar({
    required this.state,
    required this.showTitle,
    this.onReconnect,
    this.onFullScreen,
    this.onClose,
  });

  final ComputerState state;
  final bool showTitle;
  final VoidCallback? onReconnect;
  final VoidCallback? onFullScreen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    const fg = Color(0xFFE8ECEF);
    final button = IconButton.styleFrom(
      foregroundColor: fg,
      disabledForegroundColor: const Color(0x40E8ECEF),
      visualDensity: VisualDensity.compact,
    );
    return Container(
      height: showTitle ? 52 : 38,
      padding: context.insetsDirectional(EdgeInsetsDirectional.only(start: showTitle ? 16 : 12, end: 4)),
      decoration: const BoxDecoration(
        color: Screen.bezel,
        border: Border(bottom: BorderSide(color: Screen.bezelEdge)),
      ),
      child: Row(
        children: [
          if (showTitle) ...[
            Icon(AppIcons.monitor, size: context.iconSize(18), color: fg),
            SizedBox(width: context.space(10)),
            Text(
              context.l10n.computer,
              style: TextStyle(
                color: fg,
                fontSize: context.text.body,
                fontWeight: context.weight(700),
              ),
            ),
            SizedBox(width: context.space(12)),
          ],
          ComputerStateLight(state, size: 7),
          SizedBox(width: context.space(7)),
          Flexible(
            child: Text(
              state.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: const Color(0xB3E8ECEF), fontSize: context.text.small),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: context.l10n.reconnect,
            style: button,
            iconSize: context.iconSize(18),
            onPressed: onReconnect,
            icon: const Icon(AppIcons.refreshCw),
          ),
          if (onFullScreen != null)
            IconButton(
              tooltip: context.l10n.fullScreen,
              style: button,
              iconSize: context.iconSize(18),
              onPressed: onFullScreen,
              icon: const Icon(AppIcons.maximize),
            ),
          if (onClose != null)
            IconButton(
              tooltip: context.l10n.close,
              style: button,
              iconSize: context.iconSize(18),
              onPressed: onClose,
              icon: const Icon(AppIcons.close),
            ),
        ],
      ),
    );
  }
}
