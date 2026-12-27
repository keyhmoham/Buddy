import 'dart:async';

import 'live_connection.dart';
import 'live_event.dart';

/// Keeps something read from the node as it is there: reads it again whenever
/// the node says that it changed.
///
/// Changes that arrive while a read is running lead to one more read after it,
/// and never to two at once, however many they are.
class LiveReader {
  /// Reads through [read], which must not throw. [unheard] is how often it
  /// reads while the node announces nothing. [take] is for events that carry
  /// what changed: it applies one and says whether that was enough, so nothing
  /// is read. It is not asked while a read runs.
  LiveReader(
    LiveConnection live,
    LiveInterest interest,
    this._read, {
    required Duration unheard,
    this.rest = const Duration(milliseconds: 250),
    bool Function(LiveEvent event)? take,
  }) {
    _subscription = live.listen(interest, unheard: unheard, (event) {
      if (_running == null && take != null && take(event)) return;
      unawaited(refresh());
    });
  }

  final Future<void> Function() _read;

  /// The least time between the end of a read and the next one.
  final Duration rest;

  late final LiveSubscription _subscription;
  Future<void>? _running;
  bool _again = false;
  bool _closed = false;

  /// What was just heard is newer than what a running read will bring: reads
  /// once more after it.
  void overtaken() {
    if (_running != null) _again = true;
  }

  /// Reads now, or once more after the read that is running.
  Future<void> refresh() {
    if (_closed) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop();
  }

  Future<void> _loop() async {
    try {
      do {
        _again = false;
        await _read();
        if (_again && !_closed) await Future<void>.delayed(rest);
      } while (_again && !_closed);
    } finally {
      _running = null;
    }
  }

  void close() {
    _closed = true;
    _subscription.cancel();
  }
}
