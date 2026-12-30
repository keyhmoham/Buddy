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
  return ref.watch(tootiServiceProvider).fetchSpaces();
});

/// The person's direct chats, for a page that offers them to pick from. The
/// chat list itself is `chatsProvider`.
final directChatsProvider = FutureProvider.autoDispose<List<ChatSummary>>((ref) {
  ref
    ..watch(accountIdProvider)
    ..follow(const {'direct'});
  return ref.watch(tootiServiceProvider).fetchChats();
});

/// The agents and apps of a space.
final spaceBotsProvider = FutureProvider.autoDispose.family<List<Bot>, String>((ref, space) {
  ref.follow(const {'members'}, space: space);
  return ref.watch(tootiServiceProvider).fetchSpaceBots(space);
});

/// The person's chat with their assistant.
final assistantChatProvider = FutureProvider<ChatSummary>((ref) {
  ref.watch(accountIdProvider);
  return ref.watch(tootiServiceProvider).openSaved();
});

/// Which apps of a space each person uses with an own account, and whether
/// this person has connected theirs, by bot.
typedef SpaceConnections = Map<String, ({String auth, bool connected, String name})>;

final spaceConnectionsProvider = FutureProvider.autoDispose.family<SpaceConnections, String>((ref, space) {
  ref
    ..follow(const {'members'}, space: space)
    ..follow(const {'connections'});
  return ref.watch(tootiServiceProvider).toolConnections(space);
});

/// The person's own assistant; null on a node without one.
final assistantProvider = FutureProvider<Bot?>((ref) {
  ref
    ..watch(accountIdProvider)
    ..follow(const {'bots'}, unheard: const Duration(minutes: 10));
  return ref.watch(tootiServiceProvider).fetchDmAssistant();
});
