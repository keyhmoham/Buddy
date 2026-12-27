import 'dart:async';

/// Tells the node every little while that someone looks at a computer, which
/// it counts as use. [on] while they do.
class KeepAwake {
  KeepAwake(this._tell);

  final Future<void> Function() _tell;
  Timer? _timer;

  set on(bool on) {
    if (on == (_timer != null)) return;
    _timer?.cancel();
    _timer = null;
    if (!on) return;
    unawaited(_tell());
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => _tell());
  }
}
