import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../domain/addressees.dart';

/// Who a person can name in a chat, and the apps of its space with the
/// accounts they are connected with.
typedef ChatHelpers = ({List<Bot> agents, List<Bot> apps, SpaceConnections connections});

/// A chat, by what decides who helps in it: its [space], whether the person's
/// own assistant is [invited], and the agent it is with.
typedef HelpersOf = ({String space, bool invited, ({String id, String botId})? agent});

final chatHelpersProvider = FutureProvider.autoDispose.family<ChatHelpers, HelpersOf>((ref, of) async {
  // One that cannot be read leaves the others as they are.
  Future<T?> quietly<T>(Future<T> read) => read.then<T?>((value) => value, onError: (_) => null);
  final (assistant, bots, connections) = await (
    of.invited ? quietly(ref.watch(assistantProvider.future)) : Future<Bot?>.value(),
    of.space.isEmpty ? Future.value(const <Bot>[]) : ref.watch(spaceBotsProvider(of.space).future),
    of.space.isEmpty
        ? Future<SpaceConnections?>.value()
        : quietly(ref.watch(spaceConnectionsProvider(of.space).future)),
  ).wait;
  final agents = <Bot>[];
  void add(Bot? bot) {
    if (bot == null || bot.id.isEmpty) return;
    if (agents.any((a) => a.id == bot.id || (a.accountId.isNotEmpty && a.accountId == bot.accountId))) return;
    agents.add(bot);
  }

  add(assistant);
  bots.where((b) => b.isAgent).forEach(add);
  if (of.agent case (:final id, :final botId)) {
    final peer = Addressees(ChatPeer(id: id, botId: botId, kind: 'bot'), agents);
    if (!agents.any(peer.isPeer)) {
      add(await quietly(ref.watch(tootiServiceProvider).fetchBot(botId.isNotEmpty ? botId : id)));
    }
  }
  return (
    agents: agents,
    apps: [
      for (final b in bots)
        if (b.isTool && !b.isSandbox) b,
    ],
    connections: connections ?? const {},
  );
});
