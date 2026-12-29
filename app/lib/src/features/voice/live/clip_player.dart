/// The player of the node's speech clips: the browser's own audio element on the web, `just_audio` on devices.
library;

export 'clip_player_io.dart' if (dart.library.js_interop) 'clip_player_web.dart';
