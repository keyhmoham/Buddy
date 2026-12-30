import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live/live_event.dart';
import '../../domain/models/receipt.dart';
import '../providers.dart';

/// How far anyone else has read each chat, for the ticks of what the person
/// wrote ([Receipt]). Every chat of every kind keeps its mark here: a room or a
/// thread by its id, a direct chat by the other side's, a messenger's chat by
/// its own. A mark only moves forward, and moving one draws again only the
/// ticks that it turns.
class ReadMarks extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() {
    final me = ref.watch(accountIdProvider);
    ref
      ..hear(const LiveInterest({'read'}), (e) {
        if (DateTime.tryParse('${e.data['at'] ?? ''}') case final at?) {
          reach({'${e.data['room'] ?? ''}': Receipt.placeAt(at)});
        }
      })
      ..hear(const LiveInterest({'direct'}), (e) {
        final read = directReadOf(e);
        if (read != null && read.by != me) reach({read.by: Receipt.placeAt(read.at)});
      });
    return const {};
  }

  /// Moves the marks of chats forward to [marks]; one that is there already, or
  /// further, stays.
  void reach(Map<String, int> marks) {
    final further = {
      for (final MapEntry(key: chat, value: place) in marks.entries)
        if (chat.isNotEmpty && place > (state[chat] ?? 0)) chat: place,
    };
    if (further.isNotEmpty) state = {...state, ...further};
  }
}

final readMarksProvider = NotifierProvider<ReadMarks, Map<String, int>>(ReadMarks.new);

/// What a `direct` event says when it only tells that one side read the
/// conversation: who, whose messages, and up to when. Null for any other.
({String by, String peer, DateTime at})? directReadOf(LiveEvent e) {
  final read = e.data['read'];
  if (read is! Map) return null;
  final at = DateTime.tryParse('${read['at'] ?? ''}');
  return at == null ? null : (by: '${read['by'] ?? ''}', peer: '${read['peer'] ?? ''}', at: at);
}
