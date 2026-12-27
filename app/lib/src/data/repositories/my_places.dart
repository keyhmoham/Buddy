import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/bot.dart';
import '../../domain/models/chat_summary.dart';
import '../../domain/models/space.dart';
import '../providers.dart';

/// The spaces the signed-in person is in: read once for the whole app, and
/// again when the node says that one changed.
final mySpacesProvider = FutureProvider<List<Workspace>>((ref) {
  ref
    ..watch(accountIdProvider)
    ..follow(const {'space', 'members'});
  return ref.watch(buddyServiceProvider).fetchSpaces();
});

/// The person's direct chats, for a page that offers them to pick from. The
/// chat list itself is `chatsProvider`.
final directChatsProvider = FutureProvider.autoDispose<List<ChatSummary>>((ref) {
  ref
    ..watch(accountIdProvider)
    ..follow(const {'direct'});
  return ref.watch(buddyServiceProvider).fetchChats();
});

/// The agents and apps of a space.
final spaceBotsProvider = FutureProvider.autoDispose.family<List<Bot>, String>((ref, space) {
  ref.follow(const {'members'}, space: space);
  return ref.watch(buddyServiceProvider).fetchSpaceBots(space);
});
