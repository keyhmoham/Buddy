import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../data/providers.dart';
import 'music_engine.dart';
import 'music_track.dart';

part 'music_player.freezed.dart';

enum MusicRepeat { off, all, one }

/// What the one music player of the app is doing. The position is not here: it changes many times a second and only
/// the seek bar needs it ([musicPositionProvider]).
@freezed
abstract class MusicState with _$MusicState {
  const MusicState._();

  const factory MusicState({
    /// What plays, in order: the music of the chat it was started from.
    @Default([]) List<MusicTrack> queue,

    /// Where in [queue] the player is, -1 when nothing was started.
    @Default(-1) int index,
    @Default(false) bool playing,

    /// The track is being opened or is buffering.
    @Default(false) bool loading,

    /// The track could not be played.
    @Default(false) bool failed,
    @Default(Duration.zero) Duration length,
    @Default(MusicRepeat.off) MusicRepeat repeat,
    @Default(false) bool shuffle,
    @Default(1.0) double speed,

    /// The name of the chat or room the queue comes from.
    @Default('') String sourceTitle,

    /// The chat or room has older music that is not in [queue] yet.
    @Default(false) bool hasMore,
  }) = _MusicState;

  MusicTrack? get current => index >= 0 && index < queue.length ? queue[index] : null;
}

/// The sound of the app: one engine, made when the first track is played and gone with the account.
final musicEngineProvider = Provider<MusicEngine>((ref) {
  ref.watch(accountIdProvider);
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final musicPlayerProvider = NotifierProvider<MusicPlayer, MusicState>(MusicPlayer.new);

/// How far the current track has played.
final musicPositionProvider = StreamProvider.autoDispose<Duration>((ref) {
  if (ref.watch(musicPlayerProvider.select((s) => s.current == null))) return const Stream<Duration>.empty();
  return ref.watch(musicEngineProvider).position;
});

/// Whether the full player is on screen, so that the small one above the pages gives way to it.
final musicPageOpenProvider = NotifierProvider<MusicPageOpen, bool>(MusicPageOpen.new);

class MusicPageOpen extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(accountIdProvider);
    return false;
  }

  void set({required bool open}) => state = open;
}

/// The one music player: a queue of the music of a chat, played one after the other, from any chat of any messenger or
/// room of Decillion. Where a track was started from, the music around it follows, newest first, as the chat's media
/// are read.
class MusicPlayer extends Notifier<MusicState> {
  /// How many pages of a chat are read to find the track that was tapped. A track further back plays alone.
  static const _searchPages = 40;

  /// How far from the end of the queue the next page is asked for.
  static const _lookAhead = 3;

  /// A track that has played this long starts again, not the one before it, when Previous is tapped.
  static const _restartAfter = Duration(seconds: 3);

  MusicEngine? _engine;
  final _subscriptions = <StreamSubscription<Object?>>[];
  Duration _position = Duration.zero;

  MusicSource? _source;
  String _cursor = '';
  bool _end = true;
  bool _readingPage = false;

  /// Bumps when another chat's music starts, so what is still being read for the old one is dropped.
  int _generation = 0;

  /// Bumps with each track that is opened, so that a slow one cannot start after a newer choice.
  int _opening = 0;

  final _history = <String>[];
  final _random = math.Random();

  @override
  MusicState build() {
    ref
      ..watch(accountIdProvider)
      ..onDispose(_detach);
    return const MusicState();
  }

  MusicEngine _attach() {
    final MusicEngine engine = _engine ?? ref.read(musicEngineProvider);
    _engine = engine;
    if (_subscriptions.isEmpty) {
      _subscriptions
        ..add(
          engine.status.listen((s) {
            state = state.copyWith(
              playing: s.playing && s.phase != MusicPhase.completed,
              loading: s.phase == MusicPhase.loading,
            );
            if (s.phase == MusicPhase.completed) unawaited(_ended());
          }),
        )
        ..add(
          engine.duration.listen((d) {
            if (d != null && d > Duration.zero) state = state.copyWith(length: d);
          }),
        )
        ..add(engine.position.listen((p) => _position = p));
    }
    return engine;
  }

  void _detach() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _subscriptions.clear();
    _engine = null;
    _generation++;
    _opening++;
  }

  /// Plays [track]. With a [source], the music of the same chat or room follows it in the queue.
  Future<void> play(MusicTrack track, {MusicSource? source}) async {
    final at = state.queue.indexWhere((t) => t.id == track.id);
    if (source != null && source.id == _source?.id && at >= 0) return _open(at);
    final gen = ++_generation;
    _source = source;
    _cursor = '';
    _end = source == null;
    _readingPage = false;
    _history.clear();
    state = state.copyWith(queue: [track], index: -1, sourceTitle: source?.title ?? '', hasMore: source != null);
    unawaited(_find(gen, track.id));
    return _open(0);
  }

  /// Reads the chat's music from its newest until the track that was tapped is found, so that what is newer is
  /// there for Previous and what is older for Next.
  Future<void> _find(int gen, String id) async {
    final before = <MusicTrack>[];
    for (var pages = 1; gen == _generation; pages++) {
      final page = await _read(gen);
      if (page == null) return;
      final at = page.indexWhere((t) => t.id == id);
      if (at >= 0) {
        before.addAll(page.take(at));
        _join(before, page.skip(at + 1));
        if (state.index >= state.queue.length - _lookAhead && !_end) unawaited(_more());
        return;
      }
      before.addAll(page);
      if (pages >= _searchPages || _end) {
        // Not found: it plays alone, since what was read is not known to come before or after it.
        _end = true;
        state = state.copyWith(hasMore: false);
        return;
      }
    }
  }

  /// Another page of the chat, or null when there is none or it could not be read.
  Future<List<MusicTrack>?> _read(int gen) async {
    final source = _source;
    if (source == null || _end || _readingPage) return null;
    _readingPage = true;
    try {
      final page = await source.load(_cursor);
      if (gen != _generation) return null;
      _cursor = page.next;
      _end = page.next.isEmpty || page.tracks.isEmpty;
      state = state.copyWith(hasMore: !_end);
      return page.tracks;
    } catch (_) {
      return null;
    } finally {
      _readingPage = false;
    }
  }

  /// Puts [before] in front of the queue and [after] behind it, leaving out what it already has.
  void _join(Iterable<MusicTrack> before, Iterable<MusicTrack> after) {
    final have = {for (final t in state.queue) t.id};
    final pre = [
      for (final t in before)
        if (have.add(t.id)) t,
    ];
    final post = [
      for (final t in after)
        if (have.add(t.id)) t,
    ];
    state = state.copyWith(queue: [...pre, ...state.queue, ...post], index: state.index + pre.length);
  }

  Future<void> _more() async {
    final gen = _generation;
    final page = await _read(gen);
    if (page != null && gen == _generation) _join(const [], page);
  }

  Future<void> _open(int i) async {
    final track = state.queue[i];
    final token = ++_opening;
    final engine = _attach();
    final was = state.current;
    if (was != null && was.id != track.id) {
      _history.add(was.id);
      if (_history.length > 100) _history.removeAt(0);
    }
    state = state.copyWith(index: i, loading: true, failed: false, length: track.duration);
    try {
      await engine.open(track);
      if (token != _opening) return;
      await engine.setSpeed(state.speed);
      unawaited(engine.play());
    } catch (_) {
      if (token != _opening) return;
      state = state.copyWith(loading: false, playing: false, failed: true);
      return;
    }
    if (state.index >= state.queue.length - _lookAhead && !_end) unawaited(_more());
  }

  Future<void> toggle() async {
    final track = state.current;
    final engine = _engine;
    if (track == null || engine == null) return;
    if (state.failed) return _open(state.index);
    if (state.playing) return engine.pause();
    if (state.length > Duration.zero && _position >= state.length) await engine.seek(Duration.zero);
    unawaited(engine.play());
  }

  Future<void> pause() async => state.playing ? _engine?.pause() : null;

  /// Plays on if it is paused (the play key of a headset, which must not pause what already plays).
  Future<void> resume() async => state.playing ? null : toggle();

  Future<void> seek(Duration to) async => _engine?.seek(to);

  /// The next track. When shuffling it is a random one; at the end of the queue older music is read in first.
  Future<void> next() => _step();

  /// Goes to the next track; false when there is none (the end of the queue, with repeat off).
  Future<bool> _step() async {
    final queue = state.queue;
    if (queue.isEmpty) return false;
    if (state.shuffle && queue.length > 1) {
      var to = state.index;
      while (to == state.index) {
        to = _random.nextInt(queue.length);
      }
      await _open(to);
      return true;
    }
    if (state.index + 1 >= queue.length && !_end) await _more();
    if (state.index + 1 < state.queue.length) {
      await _open(state.index + 1);
      return true;
    }
    if (state.repeat == MusicRepeat.all) {
      await _open(0);
      return true;
    }
    return false;
  }

  Future<void> previous() async {
    if (_position > _restartAfter || state.queue.length < 2) return seek(Duration.zero);
    if (state.shuffle) {
      while (_history.isNotEmpty) {
        final to = state.queue.indexWhere((t) => t.id == _history.removeLast());
        if (to >= 0 && to != state.index) return _open(to);
      }
      return seek(Duration.zero);
    }
    if (state.index > 0) return _open(state.index - 1);
    if (state.repeat == MusicRepeat.all) return _open(state.queue.length - 1);
    return seek(Duration.zero);
  }

  /// A track of the queue, tapped in the list.
  Future<void> jumpTo(int i) async => i >= 0 && i < state.queue.length ? _open(i) : null;

  /// A track ended: the same again, the next, or stop at the end of the queue.
  Future<void> _ended() async {
    if (state.repeat == MusicRepeat.one) {
      await _engine?.seek(Duration.zero);
      unawaited(_engine?.play() ?? Future<void>.value());
      return;
    }
    if (await _step()) return;
    // The end of the queue: it stays on its last track, at the start, paused.
    await _engine?.pause();
    await _engine?.seek(Duration.zero);
  }

  void cycleRepeat() => state = state.copyWith(repeat: MusicRepeat.values[(state.repeat.index + 1) % 3]);

  void toggleShuffle() => state = state.copyWith(shuffle: !state.shuffle);

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    await _engine?.setSpeed(speed);
  }

  /// Stops the music and puts the player away.
  Future<void> close() async {
    _generation++;
    _opening++;
    _source = null;
    _end = true;
    _history.clear();
    final engine = _engine;
    state = const MusicState();
    await engine?.stop();
  }
}
