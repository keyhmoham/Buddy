import 'package:just_audio/just_audio.dart';

import '../../../elpian/core/media_file.dart';
import 'live_speaker.dart';

/// The player a live voice chat uses on this platform.
ClipPlayer createClipPlayer() => JustAudioClipPlayer();

/// Plays clips with `just_audio`: from a temporary file on devices, a `data:`
/// URI on the web.
class JustAudioClipPlayer implements ClipPlayer {
  final _player = AudioPlayer();
  int _generation = 0;

  @override
  Future<void> play(SpeechClip clip) async {
    final mine = _generation;
    try {
      final uri = await mediaUriForBytes(clip.audio, clip.mime);
      if (mine != _generation) return;
      await _player.setAudioSource(AudioSource.uri(uri));
      if (mine != _generation) return;
      await _player.play(); // returns once it has played to its end (or stopped)
    } on PlayerInterruptedException {
      // stop() cut it off.
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _player.stop();
  }

  @override
  Future<void> dispose() => _player.dispose();
}
