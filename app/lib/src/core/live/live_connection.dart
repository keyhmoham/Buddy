import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'live_event.dart';
import 'live_writers.dart';

/// Opens a signed request whose answer is read while it is written
/// (`TootiApiClient.open`).
typedef LiveOpen =
    Future<http.StreamedResponse> Function(String path, Map<String, dynamic> body, {required Future<void> abort});

/// How the app hears of changes right now.
enum LiveMode {
  /// Nobody is signed in, or the app is in the background.
  off,

  /// Not connected yet, or trying again.
  connecting,

  /// The node writes each change into one open answer.
  streaming,

  /// Something between the app and the node holds streams back: one request at
  /// a time waits for the next change.
  asking,

  /// The node announces nothing: it is older than the live connection, or
  /// something in between lets neither way through. Things are read again at
  /// the pace each part of the app names, until a connection works.
  unheard,
}

/// The waits of a [LiveConnection]; tests shorten them.
class LiveTiming {
  const LiveTiming({
    this.firstEvent = const Duration(seconds: 8),
    this.silence = const Duration(seconds: 50),
    this.hold = const Duration(seconds: 25),
    this.firstRetry = const Duration(seconds: 1),
    this.longestRetry = const Duration(seconds: 30),
    this.oldNode = const Duration(minutes: 10),
    this.firstAgain = const Duration(seconds: 2),
    this.calm = const Duration(minutes: 1),
  });

  /// A stream whose first event has not arrived by then is held back.
  final Duration firstEvent;

  /// The node writes at least every 20 seconds; after this the line is dead.
  final Duration silence;

  /// How long one request waits when streams are held back.
  final Duration hold;
  final Duration firstRetry;
  final Duration longestRetry;

  /// How often a node without a live connection is tried again: it may have
  /// been updated.
  final Duration oldNode;

  /// How long after a request that did not reach the node everything is read
  /// again; twice as long each time that fails too.
  final Duration firstAgain;

  /// After this long without such a failure the next one is a new trouble.
  final Duration calm;
}

/// The one open request on which the node tells the app what changed
/// (`docs/live.md` in DecillionAIOS). Every part of the app that used to ask
/// the node again and again listens here instead, mostly through a
/// `LiveReader`.
///
/// It connects again by itself, waiting longer each time, and goes on where it
/// stopped. It never throws: without a connection the app shows what it has.
class LiveConnection {
  LiveConnection(this._open, {this.timing = const LiveTiming(), math.Random? random})
    : _random = random ?? math.Random();

  /// A connection that never connects, for tests and previews; [deliver]
  /// plays the node.
  LiveConnection.still() : this((_, _, {required abort}) => Completer<http.StreamedResponse>().future);

  final LiveOpen _open;
  final LiveTiming timing;
  final math.Random _random;

  final _mode = ValueNotifier(LiveMode.off);
  ValueListenable<LiveMode> get mode => _mode;

  final List<LiveSubscription> _subscriptions = [];
  final Map<String, int> _rooms = {};
  final LiveWriters _writers = LiveWriters();

  bool _wanted = false;
  bool _paused = false;
  bool _heldBack = false;
  String _cursor = '';
  String _stream = '';
  int _failures = 0;

  /// How many failures in a row are a passing trouble.
  static const _patience = 3;

  /// Counts connections: one that is not the newest gives up.
  int _turn = 0;
  Completer<void>? _abort;

  /// Someone is signed in: connect. For another person call [stop] first.
  void start() {
    if (_wanted) return;
    _wanted = true;
    _connect();
  }

  /// Nobody is signed in any more: disconnect and forget where it stopped.
  void stop() {
    _wanted = false;
    _cursor = '';
    _writers.clear();
    _disconnect();
    _owed = false;
    _agains = 0;
  }

  /// The app went to the background.
  void pause() {
    if (_paused) return;
    _paused = true;
    _disconnect();
  }

  /// The app is on screen again. A node or a network that could not stream
  /// before is tried anew.
  void resume() {
    if (!_paused) return;
    _paused = false;
    _heldBack = false;
    _connect();
  }

  void dispose() {
    _wanted = false;
    _disconnect();
    for (final s in [..._subscriptions]) {
      s.cancel();
    }
    _mode.dispose();
  }

  /// Calls [onEvent] for every event [interest] covers until it is cancelled.
  /// While the node announces nothing it is called with
  /// [LiveEvent.everything] every [unheard].
  LiveSubscription listen(LiveInterest interest, void Function(LiveEvent event) onEvent, {Duration? unheard}) {
    final s = LiveSubscription._(this, interest, onEvent, unheard);
    _subscriptions.add(s);
    s._pace(_mode.value);
    return s;
  }

  /// Follows what agents write in [room] while it is on screen. Call the
  /// returned function when it no longer is.
  VoidCallback watch(String room) {
    _rooms[room] = (_rooms[room] ?? 0) + 1;
    if (_rooms[room] == 1) _roomsChanged();
    var done = false;
    return () {
      if (done) return;
      done = true;
      final left = _rooms[room]! - 1;
      if (left > 0) {
        _rooms[room] = left;
      } else {
        _rooms.remove(room);
        _roomsChanged();
      }
    };
  }

  /// Like [listen], for events that carry the change itself ([LiveEvent.data]):
  /// that something may have been missed is nothing to them.
  LiveSubscription hear(LiveInterest interest, void Function(LiveEvent event) onEvent) => listen(interest, (e) {
    if (!e.isEverything) onEvent(e);
  });

  /// A request of the app did not reach the node. Whatever it was to read is
  /// not announced a second time, so everything on screen is read again a
  /// little later, or once the line is back. A few times only: a request that
  /// never gets through must not have the app ask forever.
  void missed() {
    if (!_wanted || _again != null) return;
    if (!_connected) {
      _owed = true;
      return;
    }
    if (_sinceAgain.elapsed > timing.calm) _agains = 0;
    if (_agains == _mostAgains) return;
    _again = Timer(timing.firstAgain * math.pow(2, _agains++).toInt(), () {
      _again = null;
      _sinceAgain
        ..reset()
        ..start();
      _connected ? deliver(LiveEvent.everything) : _owed = true;
    });
  }

  bool get _connected => _mode.value == LiveMode.streaming || _mode.value == LiveMode.asking;

  /// The next time everything is read again after [missed], how often that was
  /// in a row, and when last.
  Timer? _again;
  int _agains = 0;
  final _sinceAgain = Stopwatch();
  static const _mostAgains = 5;

  /// Something was missed while there was no connection.
  bool _owed = false;

  /// Hands an event to everyone interested in it.
  @visibleForTesting
  void deliver(LiveEvent event) {
    for (final s in [..._subscriptions]) {
      if (s.interest.covers(event)) s._onEvent(event);
    }
  }

  // ---- connecting ----

  void _connect() {
    if (!_wanted || _paused) return;
    _giveUp();
    _failures = 0;
    _setMode(LiveMode.connecting);
    unawaited(_run(++_turn));
  }

  void _disconnect() {
    _turn++;
    _stream = '';
    if (_again != null) _owed = true;
    _again?.cancel();
    _again = null;
    _giveUp();
    _setMode(LiveMode.off);
  }

  void _setMode(LiveMode m) {
    if (_mode.value == m) return;
    _mode.value = m;
    for (final s in _subscriptions) {
      s._pace(m);
    }
  }

  Future<void> _run(int turn) async {
    while (turn == _turn) {
      final end = await (_heldBack ? _ask(turn) : _listen(turn));
      if (turn != _turn) return;
      switch (end) {
        case _End.again:
          _failures = 0;
        case _End.old:
          _setMode(LiveMode.unheard);
          await _wait(timing.oldNode);
        case _End.failed:
          _heldBack = false;
          _setMode(_failures < _patience ? LiveMode.connecting : LiveMode.unheard);
          await _wait(_retryIn(_failures++));
      }
    }
  }

  /// Twice as long after each failure, and never the same for two devices, so
  /// a node that comes back is not asked by all of them at once.
  Duration _retryIn(int failures) {
    final wanted = timing.firstRetry * math.pow(2, math.min(failures, 16)).toInt();
    final longest = wanted < timing.longestRetry ? wanted : timing.longestRetry;
    return longest * (0.5 + _random.nextDouble() / 2);
  }

  Future<void> _wait(Duration d) {
    final abort = _newAbort();
    final done = Completer<void>();
    final timer = Timer(d, done.complete);
    unawaited(
      abort.future.then((_) {
        timer.cancel();
        if (!done.isCompleted) done.complete();
      }),
    );
    return done.future;
  }

  /// Ends the request or the wait that is running, which may have ended by
  /// itself.
  void _giveUp() {
    if (_abort?.isCompleted == false) _abort!.complete();
    _abort = null;
  }

  Completer<void> _newAbort() => _abort = Completer<void>();

  Map<String, dynamic> get _where => {
    'cursor': _cursor,
    'rooms': [..._rooms.keys],
  };

  /// One stream, from opening it to its end.
  Future<_End> _listen(int turn) async {
    final abort = _newAbort();
    void giveUp() {
      if (!abort.isCompleted) abort.complete();
    }

    var heard = false;
    var watchdog = Timer(timing.firstEvent, giveUp);
    final asked = [..._rooms.keys];
    try {
      final answer = await _open('/v1/live/stream', _where, abort: abort.future);
      final end = _refusal(answer.statusCode);
      if (end != null) {
        giveUp();
        return end;
      }
      await for (final line in answer.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (turn != _turn) return _End.again;
        watchdog.cancel();
        watchdog = Timer(timing.silence, giveUp);
        if (!line.startsWith('data: ')) continue;
        final frame = _decode(line.substring(6));
        if (frame == null) continue;
        if (!heard) {
          heard = true;
          _failures = 0;
          _stream = '${frame['stream'] ?? ''}';
          _setMode(LiveMode.streaming);
          if (!listEquals(asked, [..._rooms.keys])) _roomsChanged();
        }
        _take(frame);
      }
      // The node ended it (a restart, a new version).
      return _End.failed;
    } catch (_) {
      if (!heard && abort.isCompleted && turn == _turn) _heldBack = true;
      return _heldBack ? _End.again : _End.failed;
    } finally {
      watchdog.cancel();
      if (turn == _turn) _stream = '';
      giveUp();
    }
  }

  /// One waiting request, for where streams are held back.
  Future<_End> _ask(int turn) async {
    final abort = _newAbort();
    final limit = Timer(timing.hold + timing.firstEvent, () {
      if (!abort.isCompleted) abort.complete();
    });
    final rooms = [..._rooms.keys];
    try {
      final answer = await _open('/v1/live/poll', {
        ..._where,
        'wait_ms': _cursor.isEmpty ? 0 : timing.hold.inMilliseconds,
      }, abort: abort.future);
      final end = _refusal(answer.statusCode);
      if (end != null) return end;
      final frame = _decode(await answer.stream.bytesToString());
      if (turn != _turn) return _End.again;
      if (frame == null) return _End.failed;
      _setMode(LiveMode.asking);
      _take(frame);
      return _End.again;
    } catch (_) {
      // Asked again at once when the rooms on screen changed meanwhile.
      return listEquals(rooms, [..._rooms.keys]) ? _End.failed : _End.again;
    } finally {
      limit.cancel();
    }
  }

  static _End? _refusal(int status) => switch (status) {
    200 => null,
    404 || 405 => _End.old,
    _ => _End.failed,
  };

  static Map<String, dynamic>? _decode(String raw) {
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  void _take(Map<String, dynamic> frame) {
    _cursor = '${frame['cursor'] ?? _cursor}';
    if (frame['reset'] == true) _writers.clear();
    if (frame['reset'] == true || _owed) {
      _owed = false;
      deliver(LiveEvent.everything);
    }
    for (final raw in frame['events'] as List? ?? const []) {
      if (raw is! Map) continue;
      final event = LiveEvent.fromJson(raw.cast<String, dynamic>());
      if (event.data['writers'] is! List) {
        deliver(event);
        continue;
      }
      final writers = _writers.read(event);
      deliver(
        writers != null
            ? event.withData({'writers': writers})
            : LiveEvent(
                event.topic == 'answers' ? 'direct' : 'room',
                space: event.space,
                room: event.room,
                people: event.people,
              ),
      );
    }
  }

  void _roomsChanged() {
    // What was written in a room before it was opened comes whole.
    _writers.clear();
    if (_mode.value == LiveMode.asking) {
      _giveUp();
      return;
    }
    final stream = _stream;
    if (stream.isEmpty || _telling) return;
    _telling = true;
    // Leaving one room for another is one change, not two.
    scheduleMicrotask(() async {
      _telling = false;
      if (_stream != stream) return;
      try {
        final answer = await _open('/v1/live/watch', {
          'stream': stream,
          'rooms': [..._rooms.keys],
        }, abort: Completer<void>().future);
        await answer.stream.drain<void>();
        if (answer.statusCode == 404 && _stream == stream) _connect();
      } catch (_) {
        // The stream itself is in trouble then, and connects again.
      }
    });
  }

  bool _telling = false;
}

enum _End { again, failed, old }

/// Someone listening to a [LiveConnection].
class LiveSubscription {
  LiveSubscription._(this._live, this.interest, this._onEvent, this._unheard);

  final LiveConnection _live;
  final LiveInterest interest;
  final void Function(LiveEvent) _onEvent;
  final Duration? _unheard;
  Timer? _timer;

  void _pace(LiveMode mode) {
    _timer?.cancel();
    _timer = null;
    final every = _unheard;
    if (mode == LiveMode.unheard && every != null) {
      _timer = Timer.periodic(every, (_) => _onEvent(LiveEvent.everything));
    }
  }

  void cancel() {
    _timer?.cancel();
    _live._subscriptions.remove(this);
  }
}
