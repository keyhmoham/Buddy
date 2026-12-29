import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'live_speaker.dart';

/// The player a live voice chat uses on this platform.
ClipPlayer createClipPlayer() => WebClipPlayer();

/// Plays the node's speech clips with the browser's own audio element, one clip after the other on the SAME element:
/// a browser lets an element that was started by a tap keep playing new sources, while a fresh element made later by
/// code can be refused (phones). `just_audio` on the web left pieces cut off and out of step (it counts a clip as
/// played by its own bookkeeping, not by the element's `ended`), so this waits for the element itself.
class WebClipPlayer implements ClipPlayer {
  WebClipPlayer({this.limit = const Duration(minutes: 3)});

  /// The longest one clip may take: a clip that never ends must not hold up every sentence after it.
  final Duration limit;

  web.HTMLAudioElement? _element;
  Completer<void>? _done;
  String? _url;

  web.HTMLAudioElement get _audio {
    final existing = _element;
    if (existing != null) return existing;
    final audio = web.HTMLAudioElement()..preload = 'auto';
    return _element = audio;
  }

  @override
  Future<void> play(SpeechClip clip) async {
    await stop();
    final done = Completer<void>();
    _done = done;
    final blob = web.Blob(
      [clip.audio.toJS].toJS,
      web.BlobPropertyBag(type: clip.mime.isEmpty ? 'audio/mpeg' : clip.mime),
    );
    final url = web.URL.createObjectURL(blob);
    _url = url;
    final audio = _audio;
    void ended(web.Event _) {
      if (!done.isCompleted) done.complete();
    }

    void failed(web.Event _) {
      if (!done.isCompleted) done.completeError(StateError('the clip could not be played'));
    }

    final onEnded = ended.toJS;
    final onError = failed.toJS;
    audio.addEventListener('ended', onEnded);
    audio.addEventListener('error', onError);
    try {
      audio.src = url;
      audio.load();
      await audio.play().toDart;
      await done.future.timeout(limit, onTimeout: () {});
    } finally {
      audio.removeEventListener('ended', onEnded);
      audio.removeEventListener('error', onError);
      if (identical(_done, done)) _release();
    }
  }

  void _release() {
    final url = _url;
    _url = null;
    _done = null;
    if (url != null) web.URL.revokeObjectURL(url);
  }

  @override
  Future<void> stop() async {
    final done = _done;
    final audio = _element;
    if (audio != null) {
      audio.pause();
    }
    if (done != null && !done.isCompleted) done.complete();
  }

  @override
  Future<void> dispose() async {
    await stop();
    final audio = _element;
    if (audio != null) {
      audio.removeAttribute('src');
      audio.load();
    }
    _release();
    _element = null;
  }
}
