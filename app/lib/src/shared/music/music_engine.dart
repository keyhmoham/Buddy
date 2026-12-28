import 'dart:async';

import 'package:just_audio/just_audio.dart';

import '../../core/network/cached_image.dart';
import 'music_track.dart';

/// Where a track stands in the engine.
enum MusicPhase { idle, loading, ready, completed }

/// What plays the sound, so the player is tested without a speaker.
abstract class MusicEngine {
  /// The state of what is open and whether it sounds.
  Stream<({bool playing, MusicPhase phase})> get status;

  Stream<Duration> get position;

  /// The length of the open track, once the file says it.
  Stream<Duration?> get duration;

  /// Opens [track], stopped at its beginning. Throws when it cannot be played.
  Future<void> open(MusicTrack track);

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);
  Future<void> stop();
  Future<void> dispose();
}

/// The engine of the app: `just_audio`, which plays through the browser's audio element on the web and through the
/// platform's player elsewhere.
class JustAudioEngine implements MusicEngine {
  final _player = AudioPlayer();

  @override
  Stream<({bool playing, MusicPhase phase})> get status => _player.playerStateStream.map(
    (s) => (
      playing: s.playing,
      phase: switch (s.processingState) {
        ProcessingState.idle => MusicPhase.idle,
        ProcessingState.loading || ProcessingState.buffering => MusicPhase.loading,
        ProcessingState.ready => MusicPhase.ready,
        ProcessingState.completed => MusicPhase.completed,
      },
    ),
  );

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<Duration?> get duration => _player.durationStream;

  @override
  Future<void> open(MusicTrack track) async {
    try {
      await _player.setAudioSource(AudioSource.uri(Uri.parse(track.url), headers: track.headers));
    } catch (_) {
      // A stream the platform cannot read: the file kept on this device (not on the web, which has none).
      final file = await localMedia(track.url, maxBytes: 64 << 20);
      if (file == null) rethrow;
      await _player.setAudioSource(AudioSource.file(file.path));
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
