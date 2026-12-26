part of '../chat_page.dart';

/// The agents that can take part in the chat.
mixin _ChatPageAgents on _ChatPageBase {
  @override
  Future<void> _loadAgents() async {
    try {
      if (chat.direct) {
        // @decillion from users.dm_assistant; person↔agent Directs also list
        // the participant and any other agents on that conversation's space.
        final agents = <Bot>[];
        final apps = <Bot>[];
        var all = const <Bot>[];
        var connections =
            const <String, ({String auth, bool connected, String name})>{};
        if (!chat.saved) {
          final assistant = await _service.fetchDmAssistant();
          if (assistant != null) agents.add(assistant);
        }
        if (chat.spaceId.isNotEmpty) {
          final bots = await _service.fetchSpaceBots(chat.spaceId);
          try {
            all = await _service.fetchBots();
          } catch (_) {}
          try {
            connections = await _service.toolConnections(chat.spaceId);
          } catch (_) {}
          for (final b in bots) {
            if (b.isAgent) {
              if (!agents.any((a) => a.id == b.id || a.accountId == b.accountId)) {
                agents.add(b);
              }
            } else if (b.isTool && !b.isSandbox) {
              apps.add(b);
            }
          }
        }
        // Ensure the Direct's founding peer agent is known (bot id for asks).
        final peer = chat.peer;
        if (peer != null && peer.isAgent) {
          final known = agents.any((b) =>
              b.id == peer.botId ||
              b.accountId == peer.id ||
              b.id == peer.id);
          if (!known) {
            try {
              final id = peer.botId.isNotEmpty ? peer.botId : peer.id;
              final bot = await _service.fetchBot(id);
              if (bot.id.isNotEmpty &&
                  !agents.any((a) => a.id == bot.id)) {
                agents.add(bot);
              }
            } catch (_) {}
          }
        }
        if (mounted) {
          setState(() {
            _agents = agents;
            _apps = apps;
            _allBots = all;
            _connections = connections;
          });
        }
        return;
      }
      if (chat.spaceId.isEmpty) return;
      final bots = await _service.fetchSpaceBots(chat.spaceId);
      if (mounted) {
        setState(() {
          _agents = bots.where((b) => b.isAgent).toList();
          _apps = bots.where((b) => b.isTool && !b.isSandbox).toList();
        });
      }
    } catch (_) {}
  }

  /// Ids that identify the Direct chat's founding peer agent (account and bot).
  Set<String> get _participantIds {
    final peer = chat.peer;
    if (peer == null) return {};
    final ids = <String>{
      if (peer.id.isNotEmpty) peer.id,
      if (peer.botId.isNotEmpty) peer.botId,
    };
    for (final b in _agents) {
      if (b.accountId == peer.id ||
          b.id == peer.id ||
          (peer.botId.isNotEmpty &&
              (b.id == peer.botId || b.accountId == peer.botId))) {
        if (b.id.isNotEmpty) ids.add(b.id);
        if (b.accountId.isNotEmpty) ids.add(b.accountId);
      }
    }
    return ids;
  }

  bool _isParticipantAgent(Bot b) {
    final ids = _participantIds;
    return ids.contains(b.id) || ids.contains(b.accountId);
  }

  /// Whether [body] / [mentions] address the built-in @decillion assistant.
  @override
  bool _mentionsAssistant(String body, List<String> mentions) {
    if (RegExp(r'(^|[^a-z0-9-])@decillion\b', caseSensitive: false)
        .hasMatch(body)) {
      return true;
    }
    for (final a in _agents) {
      if (!a.isBuiltin) continue;
      if (_isParticipantAgent(a)) continue;
      if (mentions.contains(a.id) ||
          (a.accountId.isNotEmpty && mentions.contains(a.accountId))) {
        return true;
      }
      final handle = a.name.trim().toLowerCase().replaceFirst('@', '');
      if (handle.isNotEmpty &&
          RegExp('(^|[^a-z0-9-])@${RegExp.escape(handle)}\\b',
                  caseSensitive: false)
              .hasMatch(body)) {
        return true;
      }
    }
    return false;
  }

  /// Bot ids of agents the sender @mentioned that are not the DM participant.
  /// Includes market agents installed on the Direct; @decillion is separate.
  @override
  List<String> _otherMentionedAgentIds(List<String> mentions, String body) {
    final peerIds = _participantIds;
    final out = <String>{};
    for (final id in mentions) {
      if (id.isEmpty || peerIds.contains(id)) continue;
      final hit = _agents.where(
          (b) => b.id == id || b.accountId == id || b.name == id);
      if (hit.isEmpty) continue;
      final b = hit.first;
      if (b.isBuiltin || _isParticipantAgent(b)) continue;
      out.add(b.id);
    }
    for (final b in _agents) {
      if (b.isBuiltin || _isParticipantAgent(b)) continue;
      final handle = b.name.trim().toLowerCase().replaceFirst('@', '');
      if (handle.isEmpty) continue;
      if (RegExp('(^|[^a-z0-9-])@${RegExp.escape(handle)}\\b',
              caseSensitive: false)
          .hasMatch(body)) {
        out.add(b.id);
      }
    }
    return out.toList();
  }

  @override
  String get _assistantBotId {
    for (final b in _agents) {
      if (b.isBuiltin && b.id.isNotEmpty) return b.id;
    }
    return '';
  }

  @override
  bool _isPeerAgent(Bot bot) {
    final peer = chat.peer;
    if (peer == null || !peer.isAgent) return false;
    return bot.id == peer.botId ||
        bot.accountId == peer.id ||
        bot.id == peer.id ||
        (peer.botId.isNotEmpty && bot.accountId == peer.botId);
  }
}
