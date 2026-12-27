import 'package:flutter/material.dart';
import '../../../../design/layout/feature_visibility.dart';

/// Lets a host header open the same work and routines panels as the room
/// header. [RoomChat] fills the callbacks while it builds.
/// One thing a host adds to the message list, placed by its time.
class RoomChatEntry {
  const RoomChatEntry({required this.at, required this.child, this.id = ''});
  final DateTime at;
  final Widget child;
  final String id;
}

/// One more entry of the attach sheet.
class RoomChatAttachOption {
  const RoomChatAttachOption({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class RoomChatChrome extends ChangeNotifier {
  /// Scrolls to a message the chat holds and marks it for a moment. Null while no chat is drawn.
  void Function(String messageId)? reveal;

  VoidCallback? openWork;
  VoidCallback? openRoutines;

  /// The room this chrome belongs to (`space/room`), for what a person put away.
  String roomKey = '';
  bool _hasWork = false;
  int _workStamp = 0, _routineCount = 0;

  /// Agents work in this room now, or did (there is a run to look at), and the person has not put the entry away. A
  /// host that shows its Work entry only when something is there reads this and listens for it to change (and for
  /// [FeatureVisibility.listenable]).
  bool get showWork => _hasWork && !FeatureVisibility.hidden(FeatureVisibility.work, roomKey, _workStamp);

  /// The room has at least one routine, and the person has not put the entry away.
  bool get showRoutines =>
      _routineCount > 0 && !FeatureVisibility.hidden(FeatureVisibility.routines, roomKey, _routineCount);

  /// Puts the entries away until the room's work or routines change.
  void hideWork() => FeatureVisibility.hide(FeatureVisibility.work, roomKey, _workStamp);
  void hideRoutines() => FeatureVisibility.hide(FeatureVisibility.routines, roomKey, _routineCount);

  /// Records what the room has. [quiet] stays silent for a change made while the host builds.
  void setPresence({bool? work, int? workStamp, int? routines, bool quiet = false}) {
    final changed =
        (work != null && work != _hasWork) ||
        (workStamp != null && workStamp != _workStamp) ||
        (routines != null && routines != _routineCount);
    _hasWork = work ?? _hasWork;
    _workStamp = workStamp ?? _workStamp;
    _routineCount = routines ?? _routineCount;
    if (changed && !quiet) notifyListeners();
  }

  /// Opens the room's thread list (null when the room has none) and the
  /// label of that menu row.
  VoidCallback? openThreads;
  String threadsLabel = '';
}
