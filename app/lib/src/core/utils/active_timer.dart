import 'dart:async';

import 'package:flutter/widgets.dart';

/// A periodic [Timer] that sleeps while the app is in the background and picks up again, with one immediate run, when it
/// comes back. The app's pollers (chat lists, rooms, gadgets) used to keep asking the node, and keep rebuilding screens
/// nobody could see, for as long as the process lived.
///
/// Only a hidden or paused app sleeps: a desktop window that merely lost focus is `inactive` and still polls, since its
/// person may be reading it beside another window. Without a widgets binding (plain unit tests) it is an ordinary timer.
class ActiveTimer implements Timer, WidgetsBindingObserver {
  ActiveTimer.periodic(this._every, this._run) {
    final binding = _binding();
    binding?.addObserver(this);
    final state = binding?.lifecycleState;
    if (state == null || _awake(state)) _arm();
  }

  final Duration _every;
  final void Function(Timer) _run;
  Timer? _timer;
  bool _cancelled = false;
  int _ticks = 0;

  static WidgetsBinding? _binding() {
    try {
      return WidgetsBinding.instance;
    } catch (_) {
      return null;
    }
  }

  static bool _awake(AppLifecycleState s) => s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;

  void _arm() {
    _timer?.cancel();
    _timer = Timer.periodic(_every, (_) {
      _ticks++;
      _run(this);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_cancelled) return;
    if (_awake(state)) {
      if (_timer == null) {
        _arm();
        _ticks++;
        _run(this);
      }
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void cancel() {
    _cancelled = true;
    _timer?.cancel();
    _timer = null;
    _binding()?.removeObserver(this);
  }

  @override
  bool get isActive => !_cancelled;

  @override
  int get tick => _ticks;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
