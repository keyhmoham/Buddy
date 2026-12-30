import 'dart:async';

import 'package:tooti/src/shared/music/music_engine.dart';
import 'package:tooti/src/shared/music/music_track.dart';

/// An engine that makes no sound: what it was told is in [log], and a test makes a track end with [finish].
class FakeMusicEngine implements MusicEngine {
  final log = <String>[];
  bool playing = false;
  final _status = StreamController<({bool playing, MusicPhase phase})>.broadcast(sync: true);
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _duration = StreamController<Duration?>.broadcast(sync: true);
  String? failOn;

  @override
  Stream<({bool playing, MusicPhase phase})> get status => _status.stream;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration?> get duration => _duration.stream;

  @override
  Future<void> open(MusicTrack track) async {
    log.add('open ${track.id}');
    if (track.id == failOn) throw StateError('cannot play');
    playing = false;
    _status.add((playing: false, phase: MusicPhase.ready));
  }

  @override
  Future<void> play() async {
    log.add('play');
    playing = true;
    _status.add((playing: true, phase: MusicPhase.ready));
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    playing = false;
    _status.add((playing: false, phase: MusicPhase.ready));
  }

  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inSeconds}');
  @override
  Future<void> setSpeed(double speed) async => log.add('speed $speed');
  @override
  Future<void> stop() async => log.add('stop');
  @override
  Future<void> dispose() async {}

  void at(Duration d) => _position.add(d);
  void finish() => _status.add((playing: true, phase: MusicPhase.completed));
}
