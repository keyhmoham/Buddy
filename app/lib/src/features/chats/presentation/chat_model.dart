import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';
import '../../../data/services/buddy_service.dart';
import '../../../core/utils/active_timer.dart';
import '../../../domain/models/bot.dart';

/// One conversation of the messenger, direct or a project room: its messages,
/// kept fresh, the agents that take part in it and what the person does in it.
class ChatModel extends ChangeNotifier {
  ChatModel(this.service, this.chat);
  final BuddyService service;

  ChatSummary chat;

  /// The open thread of the chat's room; null for its main thread.
  RoomThread? thread;
  RoomChatPage page = const RoomChatPage();
  List<Bot> agents = const [], apps = const [], allBots = const [];
  Map<String, ({String auth, bool connected, String name})> connections =
      const {};

  /// Until the first read of this chat ends, well or not.
  bool waiting = true;
  bool loadingOlder = false;

  bool _loading = false, _gone = false;

  /// A refresh was asked for while one was running: the running one may have
  /// read the chat before what just changed (a message sent, an answer
  /// started), so it runs again as soon as that one ends.
  bool _reloadAfter = false;
  DateTime? _seen;

  Timer? _poll;

  /// Polling ticks every second; an idle chat loads on every third tick.
  int _tick = 0;

  /// After sending, the chat is polled every second until then, so an answer
  /// that starts (the "thinking" bubble) and ends quickly is still seen.
  DateTime _fastUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// Where the open conversation's messages live: the thread, else the room.
  String get roomId => thread?.id ?? chat.roomId;
  String get peerId => chat.peer?.id ?? chat.roomId;

  /// A talk with the assistant or with an agent.
  bool get withAi =>
      chat.isBuddy || (chat.direct && (chat.peer?.isAgent ?? false));

  /// Finds the space of a direct chat (its desk, the agents it can name).
  Future<void> bind() async {
    if (!chat.direct) return;
    try {
      final enriched = await service.ensureDirectSpace(chat);
      if (_gone) return;
      if (enriched.spaceId != chat.spaceId ||
          enriched.roomId != chat.roomId ||
          enriched.peer?.botId != chat.peer?.botId ||
          enriched.peer?.kind != chat.peer?.kind) {
        chat = enriched;
        notifyListeners();
      }
    } catch (_) {
      // The chat works without it.
    }
  }

  /// Reads the chat again and again, faster while an answer is on its way.
  void follow() => _poll = ActiveTimer.periodic(const Duration(seconds: 1), (
    _,
  ) {
    _tick++;
    final fast = page.working.isNotEmpty || DateTime.now().isBefore(_fastUntil);
    if (fast || _tick % 3 == 0) load();
  });

  @override
  void dispose() {
    _gone = true;
    _poll?.cancel();
    super.dispose();
  }

  /// The conversation as the last visit left it (offline cache), shown before the node answers. It only
  /// fills an empty page: a live answer that arrived first, or messages already shown, are never replaced by it.
  Future<void> showCached() async {
    try {
      final thread = roomId;
      final kept = chat.direct
          ? await service.fromCache(() => service.fetchDirectChat(peerId))
          : await service.fromCache(
              () => service.fetchRoomChat(chat.spaceId, thread),
            );
      if (_gone || !waiting || thread != roomId) return;
      page = kept;
      waiting = false;
      notifyListeners();
    } catch (_) {
      // Nothing cached (or the cache is off): the chat waits for the node as before.
    }
  }

  Future<void> load() async {
    if (_loading) {
      _reloadAfter = true;
      return;
    }
    _loading = true;
    var switched = false;
    try {
      final thread = roomId;
      final res = chat.direct
          ? await service.fetchDirectChat(peerId)
          : await service.fetchRoomChat(chat.spaceId, thread);
      if (_gone) return;
      if (thread != roomId) {
        switched = true;
        return;
      }
      final old = page;
      final msgs = mergeNewestRoomMessages(old.messages, res.messages);
      final holdsOlder = msgs.length > res.messages.length;
      final hasMore = holdsOlder ? old.hasMore : res.hasMore;
      final changed =
          msgs.length != old.messages.length ||
          List.generate(msgs.length, (i) => i).any(
            (i) =>
                i >= old.messages.length ||
                !old.messages[i].hasSameContentAs(msgs[i]),
          ) ||
          res.working != old.working ||
          res.workingDetail != old.workingDetail ||
          res.typing.join('\n') != old.typing.join('\n') ||
          res.peerSeenAt != old.peerSeenAt ||
          res.blocked != old.blocked ||
          res.canSend != old.canSend ||
          hasMore != old.hasMore;
      if (changed || waiting) {
        page = res.copyWith(messages: msgs, hasMore: hasMore);
        chat = chat.copyWith(blocked: res.blocked, canSend: res.canSend);
        waiting = false;
        notifyListeners();
      }
      _markSeen(msgs);
    } catch (_) {
      if (waiting && !_gone) {
        waiting = false;
        notifyListeners();
      }
    } finally {
      _loading = false;
      final again = _reloadAfter;
      _reloadAfter = false;
      if ((switched || again) && !_gone) unawaited(load());
    }
  }

  Future<void> loadOlder() async {
    if (loadingOlder || !page.hasMore || page.messages.isEmpty) return;
    loadingOlder = true;
    notifyListeners();
    try {
      final oldest = page.messages.first;
      final thread = roomId;
      final res = chat.direct
          ? await service.fetchDirectChat(peerId, before: oldest.createdAt)
          : await service.fetchRoomChat(
              chat.spaceId,
              thread,
              before: oldest.createdAt,
            );
      if (_gone || thread != roomId) return;
      page = page.copyWith(
        messages: mergeOlderRoomMessages(page.messages, res.messages),
        hasMore: res.hasMore,
      );
      notifyListeners();
    } catch (_) {
    } finally {
      loadingOlder = false;
      if (!_gone) notifyListeners();
    }
  }

  void _markSeen(List<RoomMessage> msgs) {
    if (msgs.isEmpty) return;
    final newest = msgs
        .map((m) => m.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    if (_seen != null && !newest.isAfter(_seen!)) return;
    _seen = newest;
    if (chat.direct) {
      unawaited(service.markDirectRead(peerId).catchError((_) {}));
    } else {
      unawaited(service.markSeen(chat.spaceId, newest).catchError((_) {}));
    }
  }

  Future<void> send(
    String body,
    List<String> mentions,
    List<String> attachments, {
    String replyTo = '',
  }) async {
    if (chat.direct) {
      final others = _otherMentionedAgentIds(mentions, body);
      final assistant = _mentionsAssistant(body, mentions);
      final peer = chat.peer;
      final agentPeer = peer != null && peer.isAgent && !chat.saved;

      if (agentPeer && chat.spaceId.isNotEmpty) {
        // Person↔agent Direct on its space room. Backend directMentions:
        //   • no other agents named → founding peer agent runs
        //   • other agents @mentioned → those run (peer need not be named)
        // Replies are stored as users.directs (visible in dm_list).
        final List<String> address;
        if (others.isEmpty && !assistant) {
          address = const []; // bare → peer
        } else if (others.isNotEmpty) {
          address = others;
        } else {
          // Only @decillion: do not auto-run the peer.
          final aid = _assistantBotId;
          address = aid.isEmpty ? const [] : [aid];
        }
        final sent = await service.sendRoomMessage(
          chat.spaceId,
          chat.roomId,
          body,
          mentions: address,
          attachments: attachments,
          replyTo: replyTo,
        );
        // Person↔person assistant path; also fine after a Direct store.
        if (assistant &&
            others.isEmpty &&
            sent.id.isNotEmpty &&
            address.isEmpty) {
          unawaited(service.dmAgentAsk(sent.id).catchError((_) {}));
        }
      } else {
        // Person↔person, or agent DM before Direct space is bound.
        // users.dm_send asks the peer agent when `to` is an agent account.
        final sent = await service.sendDirectMessage(
          peerId,
          body,
          attachments: attachments,
          replyTo: replyTo,
        );
        if (!chat.saved && assistant && sent.id.isNotEmpty) {
          unawaited(service.dmAgentAsk(sent.id).catchError((_) {}));
        }
      }
    } else {
      // Project rooms: mentioned agents only; empty mentions → none.
      await service.sendRoomMessage(
        chat.spaceId,
        roomId,
        body,
        mentions: mentions,
        attachments: attachments,
        replyTo: replyTo,
      );
    }
    _fastUntil = DateTime.now().add(const Duration(seconds: 30));
    await load();
  }

  Future<void> loadAgents() async {
    try {
      if (chat.direct) {
        // @decillion from users.dm_assistant; person↔agent Directs also list
        // the participant and any other agents on that conversation's space.
        final found = <Bot>[];
        final foundApps = <Bot>[];
        var all = const <Bot>[];
        var links =
            const <String, ({String auth, bool connected, String name})>{};
        if (!chat.saved) {
          final assistant = await service.fetchDmAssistant();
          if (assistant != null) found.add(assistant);
        }
        if (chat.spaceId.isNotEmpty) {
          final bots = await service.fetchSpaceBots(chat.spaceId);
          try {
            all = await service.fetchBots();
          } catch (_) {}
          try {
            links = await service.toolConnections(chat.spaceId);
          } catch (_) {}
          for (final b in bots) {
            if (b.isAgent) {
              if (!found.any(
                (a) => a.id == b.id || a.accountId == b.accountId,
              )) {
                found.add(b);
              }
            } else if (b.isTool && !b.isSandbox) {
              foundApps.add(b);
            }
          }
        }
        // Ensure the Direct's founding peer agent is known (bot id for asks).
        final peer = chat.peer;
        if (peer != null && peer.isAgent) {
          final known = found.any(
            (b) =>
                b.id == peer.botId || b.accountId == peer.id || b.id == peer.id,
          );
          if (!known) {
            try {
              final id = peer.botId.isNotEmpty ? peer.botId : peer.id;
              final bot = await service.fetchBot(id);
              if (bot.id.isNotEmpty && !found.any((a) => a.id == bot.id)) {
                found.add(bot);
              }
            } catch (_) {}
          }
        }
        if (!_gone) {
          agents = found;
          apps = foundApps;
          allBots = all;
          connections = links;
          notifyListeners();
        }
        return;
      }
      if (chat.spaceId.isEmpty) return;
      final bots = await service.fetchSpaceBots(chat.spaceId);
      if (!_gone) {
        agents = bots.where((b) => b.isAgent).toList();
        apps = bots.where((b) => b.isTool && !b.isSandbox).toList();
        notifyListeners();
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
    for (final b in agents) {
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
  bool _mentionsAssistant(String body, List<String> mentions) {
    if (RegExp(
      r'(^|[^a-z0-9-])@decillion\b',
      caseSensitive: false,
    ).hasMatch(body)) {
      return true;
    }
    for (final a in agents) {
      if (!a.isBuiltin) continue;
      if (_isParticipantAgent(a)) continue;
      if (mentions.contains(a.id) ||
          (a.accountId.isNotEmpty && mentions.contains(a.accountId))) {
        return true;
      }
      final handle = a.name.trim().toLowerCase().replaceFirst('@', '');
      if (handle.isNotEmpty &&
          RegExp(
            '(^|[^a-z0-9-])@${RegExp.escape(handle)}\\b',
            caseSensitive: false,
          ).hasMatch(body)) {
        return true;
      }
    }
    return false;
  }

  /// Bot ids of agents the sender @mentioned that are not the DM participant.
  /// Includes market agents installed on the Direct; @decillion is separate.
  List<String> _otherMentionedAgentIds(List<String> mentions, String body) {
    final peerIds = _participantIds;
    final out = <String>{};
    for (final id in mentions) {
      if (id.isEmpty || peerIds.contains(id)) continue;
      final hit = agents.where(
        (b) => b.id == id || b.accountId == id || b.name == id,
      );
      if (hit.isEmpty) continue;
      final b = hit.first;
      if (b.isBuiltin || _isParticipantAgent(b)) continue;
      out.add(b.id);
    }
    for (final b in agents) {
      if (b.isBuiltin || _isParticipantAgent(b)) continue;
      final handle = b.name.trim().toLowerCase().replaceFirst('@', '');
      if (handle.isEmpty) continue;
      if (RegExp(
        '(^|[^a-z0-9-])@${RegExp.escape(handle)}\\b',
        caseSensitive: false,
      ).hasMatch(body)) {
        out.add(b.id);
      }
    }
    return out.toList();
  }

  String get _assistantBotId {
    for (final b in agents) {
      if (b.isBuiltin && b.id.isNotEmpty) return b.id;
    }
    return '';
  }

  bool isPeer(Bot bot) {
    final peer = chat.peer;
    if (peer == null || !peer.isAgent) return false;
    return bot.id == peer.botId ||
        bot.accountId == peer.id ||
        bot.id == peer.id ||
        (peer.botId.isNotEmpty && bot.accountId == peer.botId);
  }

  void typing() => unawaited(
    (chat.direct
            ? service.directTyping(peerId)
            : service.setTyping(chat.spaceId, roomId, true))
        .catchError((_) {}),
  );

  /// Runs [change] and reads the chat again.
  Future<void> _change(Future<void> Function() change) async {
    await change();
    await load();
  }

  Future<void> edit(RoomMessage m, String body) => _change(
    () => chat.direct
        ? service.editDirectMessage(m.id, body)
        : service.editRoomMessage(m.id, body),
  );

  Future<void> delete(RoomMessage m) => _change(
    () => chat.direct
        ? service.deleteDirectMessage(m.id)
        : service.deleteRoomMessage(chat.spaceId, m.id),
  );

  void openThread(RoomThread to) {
    final next = to.isMain || to.id == chat.roomId ? null : to;
    if (next?.id == thread?.id) return;
    thread = next;
    page = const RoomChatPage();
    waiting = true;
    notifyListeners();
    unawaited(load());
  }

  Future<void> pin(bool on) async {
    await service.pinChat(peerId, on);
    if (_gone) return;
    chat = on
        ? chat.copyWith(pinnedAt: DateTime.now())
        : chat.copyWith(clearPin: true);
    notifyListeners();
  }

  Future<void> clear() => service.clearChat(peerId);

  Future<void> block(bool on) async {
    await service.blockDirect(peerId, on);
    if (_gone) return;
    chat = chat.copyWith(blocked: on);
    notifyListeners();
    await load();
  }

  Future<void> removeBot(Bot bot) async {
    await service.removeBotFromSpace(chat.spaceId, bot.id);
    await loadAgents();
  }
}
