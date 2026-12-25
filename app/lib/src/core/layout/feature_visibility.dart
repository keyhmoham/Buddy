import 'package:flutter/foundation.dart';

import 'split_pane.dart' show PaneLayout;

/// A chat shows a feature (its desk, routines, work) only when it has something in it. A person can also put one away
/// by hand; it then stays away until something new is put in it, which is what [stamp] stands for: the desk's version,
/// the number of routines, the count of runs. Kept on this device with the panes' arrangement.
abstract final class FeatureVisibility {
  static const desk = 'desk';
  static const routines = 'routines';
  static const work = 'work';

  static PaneLayout get _layout => PaneLayout.instance;

  /// Changes when anything is put away.
  static Listenable get listenable => _layout;

  static String _key(String feature, String room, int stamp) => 'hide.$feature.$room.$stamp';

  /// Whether [feature] of [room] was put away while it held what [stamp] says it holds now.
  static bool hidden(String feature, String room, int stamp) => _layout.flag(_key(feature, room, stamp));

  /// Puts [feature] of [room] away until its [stamp] changes.
  static void hide(String feature, String room, int stamp) => _layout.setFlag(_key(feature, room, stamp), true);
}
