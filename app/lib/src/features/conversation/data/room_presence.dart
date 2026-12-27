import 'dart:async';

import '../../../core/live/live_connection.dart';
import '../../../core/live/live_event.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';

/// Who types and who works in an open conversation. The node announces it with
/// what is needed to show it, so nothing is read again for it.
class RoomPresence {
  /// Of a project room or one of its threads.
  RoomPresence.room(LiveConnection live, {required this.me, required String room, required this.show}) {
    _endings.add(live.watch(room));
    _hear(live, LiveInterest(const {'typing'}, room: room), (e) => _typing(_others(e.data['accounts'])));
    _hear(live, LiveInterest(const {'activity'}, room: room), (e) => _working(e, (w) => w.agent));
  }

  /// Of the direct chat between [me] and [peer].
  RoomPresence.direct(LiveConnection live, {required this.me, required String peer, required this.show}) {
    _hear(live, LiveInterest(const {'direct_typing'}, id: peer), (e) => _typing([if (e.data['typing'] == true) '…']));
    // The page knows whom it talks to; the name is not repeated.
    _hear(live, LiveInterest(const {'answers'}, among: {me, peer}), (e) {
      if (e.isBetween(me, peer)) _working(e, (_) => 'working');
    });
  }

  final String me;

  /// Puts what changed on the page.
  final void Function(RoomChatPage Function(RoomChatPage page) change) show;

  /// The node does not say when someone just stops; it counts a person as
  /// typing for six seconds after the last key.
  static const _typingLasts = Duration(seconds: 7);

  final List<void Function()> _endings = [];
  Timer? _stopped;

  void _hear(LiveConnection live, LiveInterest interest, void Function(LiveEvent e) then) =>
      _endings.add(live.hear(interest, then).cancel);

  List<String> _others(dynamic accounts) => [
    for (final a in accounts as List? ?? const [])
      if (a is Map && a['id'] != me) ChatPeer.fromJson(a.cast<String, dynamic>()).displayName,
  ];

  void _typing(List<String> names) {
    show((page) => page.copyWith(typing: names));
    typingWas(names);
  }

  /// The page shows [names] as typing, as heard or as read from the node: they
  /// stop unless they are heard of again.
  void typingWas(List<String> names) {
    _stopped?.cancel();
    if (names.isNotEmpty) _stopped = Timer(_typingLasts, () => _typing(const []));
  }

  void _working(LiveEvent e, String Function(LiveWriter w) nameOf) {
    final writer = e.writers.firstOrNull;
    show((page) => page.copyWith(working: writer == null ? '' : nameOf(writer), workingDetail: writer?.detail ?? ''));
  }

  void close() {
    _stopped?.cancel();
    for (final end in _endings) {
      end();
    }
  }
}
