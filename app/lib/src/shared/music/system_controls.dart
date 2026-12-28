import 'music_track.dart';
import 'system_controls_actions.dart';
import 'system_controls_stub.dart' if (dart.library.js_interop) 'system_controls_web.dart' as system;

/// Tells the system what plays (null: nothing does) so that its media controls show the track and work.
/// On the web this is the browser's Media Session; other platforms have no hook yet.
void announceMusic(MusicTrack? track, {required bool playing, required SystemControlsActions actions}) =>
    system.announce(track, playing: playing, actions: actions);
