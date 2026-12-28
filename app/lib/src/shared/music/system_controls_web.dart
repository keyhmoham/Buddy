import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'music_track.dart';
import 'system_controls_actions.dart';

/// The browser's Media Session: the lock screen, the notification shade and the media keys show the track and
/// reach the player.
void announce(MusicTrack? track, {required bool playing, required SystemControlsActions actions}) {
  try {
    final session = web.window.navigator.mediaSession;
    if (track == null) {
      session.metadata = null;
      session.playbackState = 'none';
      for (final action in const ['play', 'pause', 'nexttrack', 'previoustrack']) {
        session.setActionHandler(action, null);
      }
      return;
    }
    session.metadata = web.MediaMetadata(
      web.MediaMetadataInit(title: track.title, artist: track.subtitle, album: track.chat),
    );
    session.playbackState = playing ? 'playing' : 'paused';
    session
      ..setActionHandler('play', actions.play.toJS)
      ..setActionHandler('pause', actions.pause.toJS)
      ..setActionHandler('nexttrack', actions.next.toJS)
      ..setActionHandler('previoustrack', actions.previous.toJS);
  } catch (_) {
    // A browser without a Media Session plays all the same.
  }
}
