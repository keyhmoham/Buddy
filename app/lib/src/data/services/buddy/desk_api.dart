import 'dart:async';

import '../../../domain/models/room_message.dart';
import '../../../domain/models/widget_dsl.dart';
import '../buddy_service.dart';
import 'agents_api.dart';
import 'buddy_api.dart';

/// The desk of a room.
mixin DeskApi on BuddyApi, AgentsApi {
  /// Fetch the live desk-widget DSLs of every app installed in a room.
  Future<List<DeskWidgetDsl>> fetchRoomWidgets(
      String spaceId, String roomId) async {
    final resp = await client.call('spaces', 'widget_list', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
    });
    final list = (resp.body as Map?)?['widgets'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DeskWidgetDsl.fromWidgetListEntry)
        .toList();
  }

  /// Run a widget action against an app's backend VM. The action is sent as
  /// a static ask request and the backend reply is returned.
  Future<String> widgetAction(String spaceId, String botId, String op,
      [Map<String, dynamic> args = const {}]) async {
    final resp = await client.call('spaces', 'widget_action', body: {
      'space': spaceId,
      'bot': botId,
      'op': op,
      if (args.isNotEmpty) 'args': args,
    });
    return ((resp.body as Map?)?['reply'] as String?) ?? '';
  }

  /// Store the default desk-widget DSL of an app (used as a fallback when
  /// its backend VM cannot answer a live widget ask).
  Future<void> setBotWidget(String botId, String dsl) async {
    await putBotEntity(botId, BotEntityKeys.widgetDsl, dsl);
  }

  /// Read the stored default desk-widget DSL of an app.
  Future<String> fetchBotWidget(String botId) async {
    return fetchBotEntity(botId, BotEntityKeys.widgetDsl);
  }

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

  Future<List<Packet>> fetchPackets(
      {String? peer, int limit = 50, int offset = 0}) async {
    final resp = await client.call('message', 'list', body: {
      if (peer != null && peer.isNotEmpty) 'peer': peer,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['messages'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(Packet.fromJson).toList();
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

  Future<void> setBotFrontend(String botId, String frontend) async {
    await putBotEntity(botId, BotEntityKeys.frontend, frontend);
  }
}
