import 'dart:async';

import '../../../domain/models/bot_entity_keys.dart';
import '../../../domain/models/room_message.dart';
import 'agents_api.dart';
import 'buddy_api.dart';

/// The desk of a room.
mixin DeskApi on BuddyApi, AgentsApi {

  /// Fire-and-forget packet to a user or bot.
  Future<String> sendPacket(String toId, String body,
      {String payload = ''}) async {
    final resp = await client.call('message', 'send', body: {
      'to': toId,
      'body': body,
      if (payload.isNotEmpty) 'payload': payload,
    });
    return ((resp.body as Map?)?['id'] as String?) ?? '';
  }

  Future<List<Packet>> fetchPendingRequests(
      {int limit = 50, int offset = 0}) async {
    final resp = await client.call('message', 'requests', body: {
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['requests'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(Packet.fromJson).toList();
  }

  Future<void> respondToAsk(String correlation, String body) async {
    await client.call('message', 'respond', body: {
      'correlation': correlation,
      'body': body,
    });
  }

  Future<String> fetchBotFrontend(String botId) async {
    // Canonical copy lives in the entity store under the frontend contract key.
    try {
      final e = await fetchBotEntity(botId, BotEntityKeys.frontend);
      if (e.isNotEmpty) return e;
    } catch (_) {}
    final resp =
        await client.call('bots', 'frontend_get', body: {'bot': botId});
    return ((resp.body as Map?)?['frontend'] as String?) ?? '';
  }
}
