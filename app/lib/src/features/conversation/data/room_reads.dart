import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/receipt.dart';
import '../../../domain/models/room_message.dart';

/// The threads of a room: its main one, and those opened beside it.
final roomThreadsProvider = FutureProvider.autoDispose
    .family<({RoomThread main, List<RoomThread> threads}), ({String space, String room})>((ref, at) {
      ref.follow(const {'rooms'}, space: at.space);
      return ref.watch(buddyServiceProvider).fetchRoomThreads(at.space, at.room);
    });

/// The earlier wording of an edited message, by its id.
final messageEditsProvider = FutureProvider.autoDispose.family<MessageEditHistory, String>(
  (ref, message) => ref.watch(buddyServiceProvider).fetchMessageEdits(message),
);

/// Who has seen a message, as the chat it is in answers: every chat has its own
/// way to ask (`RoomChatActions.readersOf`).
final messageReadersProvider = FutureProvider.autoDispose.family<MessageReaders, Future<MessageReaders> Function()>(
  (ref, ask) => ask(),
);
