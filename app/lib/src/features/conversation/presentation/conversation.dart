import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_connection.dart';
import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';
import '../data/room_presence.dart';
import '../domain/addressees.dart';

part 'conversation.freezed.dart';

/// One conversation of the messenger, direct or a project room: its messages
/// and the agents that take part in it.
@freezed
abstract class Conversation with _$Conversation {
  const factory Conversation({
    required ChatSummary chat,

    /// The open thread of the chat's room; null for its main thread.
    RoomThread? thread,
    @Default(RoomChatPage()) RoomChatPage page,
    @Default([]) List<Bot> agents,
    @Default([]) List<Bot> apps,
    @Default([]) List<Bot> allBots,
    @Default({}) Map<String, ({String auth, bool connected, String name})> connections,

    /// Until the first read of this chat ends, well or not.
    @Default(true) bool waiting,
    @Default(false) bool loadingOlder,
  }) = _Conversation;

  const Conversation._();

  /// Where its messages live: the thread, else the room.
  String get roomId => thread?.id ?? chat.roomId;
  String get peerId => chat.peer?.id ?? chat.roomId;

  /// A talk with the assistant or with an agent.
  bool get withAi => chat.isBuddy || (chat.direct && (chat.peer?.isAgent ?? false));

  Addressees get addressees => Addressees(chat.peer, agents);
}

/// The chat a conversation opens with, and the thread of it (null: the main
/// one).
typedef ConversationAt = ({ChatSummary chat, RoomThread? thread});

/// Keeps a [Conversation] as the node has it while its page is open, and does
/// what the person does in it.
class ConversationNotifier extends Notifier<Conversation> {
  ConversationNotifier(this._at);

  final ConversationAt _at;

  LiveReader? _reader;
  RoomPresence? _presence;
  DateTime? _seen;

  BuddyService get _service => ref.read(buddyServiceProvider);
  LiveConnection get _live => ref.read(liveProvider);

  /// Done once the chat's own space is known (its desk, the agents it can
  /// name).
  late final Future<void> bound = _bind();

  @override
  Conversation build() {
    ref.onDispose(_silence);
    unawaited(Future.microtask(_open));
    return Conversation(chat: _at.chat, thread: _at.thread);
  }

  Future<void> _open() async {
    if (!ref.mounted) return;
    unawaited(_showKept());
    await bound;
    if (!ref.mounted) return;
    _follow();
    await Future.wait([load(), loadAgents()]);
  }

  Future<void> _bind() async {
    if (!_at.chat.direct) return;
    try {
      final chat = await _service.ensureDirectSpace(_at.chat);
      if (ref.mounted) state = state.copyWith(chat: chat);
    } catch (_) {
      // The chat works without it.
    }
  }

  // ---- as the node has it ----

  void _silence() {
    _reader?.close();
    _presence?.close();
  }

  /// Listens to what changes in the open thread or direct chat.
  void _follow() {
    _silence();
    final Conversation(:chat, :roomId, :peerId) = state;
    final me = ref.read(accountIdProvider);
    _reader = LiveReader(
      _live,
      chat.direct
          ? LiveInterest(const {'direct'}, among: {me, peerId})
          : LiveInterest(const {'room'}, space: chat.spaceId, room: roomId),
      _read,
      unheard: const Duration(seconds: 3),
    );
    void show(RoomChatPage Function(RoomChatPage page) change) => state = state.copyWith(page: change(state.page));
    _presence = chat.direct
        ? RoomPresence.direct(_live, me: me, peer: peerId, show: show)
        : RoomPresence.room(_live, me: me, room: roomId, show: show);
  }

  /// The conversation as the last visit left it (offline cache), until the
  /// node answers. It never replaces what is shown already.
  Future<void> _showKept() async {
    try {
      final room = state.roomId;
      final kept = await _service.fromCache(_fetch);
      if (ref.mounted && state.waiting && room == state.roomId) state = state.copyWith(page: kept, waiting: false);
    } catch (_) {
      // Nothing kept: the chat waits for the node.
    }
  }

  Future<RoomChatPage> _fetch({DateTime? before}) => state.chat.direct
      ? _service.fetchDirectChat(state.peerId, before: before)
      : _service.fetchRoomChat(state.chat.spaceId, state.roomId, before: before);

  /// Reads the chat again.
  Future<void> load() => _reader?.refresh() ?? _read();

  Future<void> _read() async {
    final room = state.roomId;
    try {
      final read = await _fetch();
      if (!ref.mounted || room != state.roomId) return;
      final page = state.page.withNewest(read);
      if (state.waiting || !page.sameAs(state.page)) {
        state = state.copyWith(
          page: page,
          chat: state.chat.copyWith(blocked: read.blocked, canSend: read.canSend),
          waiting: false,
        );
      }
      _markSeen(page.messages);
    } catch (_) {
      if (ref.mounted && state.waiting) state = state.copyWith(waiting: false);
    }
  }

  Future<void> loadOlder() async {
    final Conversation(:page, :roomId) = state;
    if (state.loadingOlder || !page.hasMore || page.messages.isEmpty) return;
    state = state.copyWith(loadingOlder: true);
    try {
      final older = await _fetch(before: page.messages.first.createdAt);
      if (ref.mounted && roomId == state.roomId) state = state.copyWith(page: state.page.withOlder(older));
    } catch (_) {
      // Scrolling up again tries again.
    }
    if (ref.mounted) state = state.copyWith(loadingOlder: false);
  }

  void _markSeen(List<RoomMessage> messages) {
    if (messages.isEmpty) return;
    final newest = messages.map((m) => m.createdAt).reduce((a, b) => a.isAfter(b) ? a : b);
    if (_seen != null && !newest.isAfter(_seen!)) return;
    _seen = newest;
    unawaited(
      (state.chat.direct ? _service.markDirectRead(state.peerId) : _service.markSeen(state.chat.spaceId, newest))
          .catchError((_) {}),
    );
  }

  // ---- what the person does ----

  /// Sends [body]. In a direct chat the agents it names answer; with none
  /// named, the agent the chat is with does.
  Future<void> send(String body, List<String> mentions, List<String> attachments, {String replyTo = ''}) async {
    final chat = state.chat;
    if (!chat.direct) {
      await _service.sendRoomMessage(
        chat.spaceId,
        state.roomId,
        body,
        mentions: mentions,
        attachments: attachments,
        replyTo: replyTo,
      );
    } else {
      final to = state.addressees;
      final others = to.othersNamed(body, mentions), assistant = to.assistantNamed(body, mentions);
      final withAgent = (chat.peer?.isAgent ?? false) && !chat.saved && chat.spaceId.isNotEmpty;
      final String sent;
      if (withAgent) {
        final named = others.isNotEmpty || !assistant ? others : [?_filled(to.assistantId)];
        final message = await _service.sendRoomMessage(
          chat.spaceId,
          chat.roomId,
          body,
          mentions: named,
          attachments: attachments,
          replyTo: replyTo,
        );
        // The assistant is asked below when the node has no bot of it to name.
        sent = named.isEmpty ? message.id : '';
      } else {
        sent = (await _service.sendDirectMessage(state.peerId, body, attachments: attachments, replyTo: replyTo)).id;
      }
      if (assistant && !chat.saved && sent.isNotEmpty) {
        unawaited(_service.dmAgentAsk(sent).catchError((_) {}));
      }
    }
    await load();
  }

  static String? _filled(String s) => s.isEmpty ? null : s;

  /// Reads who can be named in the chat, and the apps of its space.
  Future<void> loadAgents() async {
    final chat = state.chat;
    try {
      final bots = chat.spaceId.isEmpty ? const <Bot>[] : await _service.fetchSpaceBots(chat.spaceId);
      final agents = <Bot>[];
      void add(Bot? b) {
        if (b == null || b.id.isEmpty) return;
        if (agents.any((a) => a.id == b.id || (a.accountId.isNotEmpty && a.accountId == b.accountId))) return;
        agents.add(b);
      }

      if (chat.direct && !chat.saved) add(await _service.fetchDmAssistant());
      bots.where((b) => b.isAgent).forEach(add);
      final peer = chat.peer;
      if (chat.direct && peer != null && peer.isAgent && !agents.any(Addressees(peer, agents).isPeer)) {
        add(await _quietly(_service.fetchBot(peer.botId.isNotEmpty ? peer.botId : peer.id)));
      }
      final inSpace = chat.direct && chat.spaceId.isNotEmpty;
      final all = inSpace ? await _quietly(_service.fetchBots()) : null;
      final links = inSpace ? await _quietly(_service.toolConnections(chat.spaceId)) : null;
      if (!ref.mounted) return;
      state = state.copyWith(
        agents: agents,
        apps: [for (final b in bots) if (b.isTool && !b.isSandbox) b],
        allBots: all ?? const [],
        connections: links ?? const {},
      );
    } catch (_) {
      // Naming an agent waits for the next visit.
    }
  }

  static Future<T?> _quietly<T>(Future<T> read) async {
    try {
      return await read;
    } catch (_) {
      return null;
    }
  }

  void typing() => unawaited(
    (state.chat.direct
            ? _service.directTyping(state.peerId)
            : _service.setTyping(state.chat.spaceId, state.roomId, true))
        .catchError((_) {}),
  );

  Future<void> edit(RoomMessage m, String body) async {
    await (state.chat.direct ? _service.editDirectMessage(m.id, body) : _service.editRoomMessage(m.id, body));
    await load();
  }

  Future<void> delete(RoomMessage m) async {
    await (state.chat.direct ? _service.deleteDirectMessage(m.id) : _service.deleteRoomMessage(state.chat.spaceId, m.id));
    await load();
  }

  void openThread(RoomThread to) {
    final next = to.isMain || to.id == state.chat.roomId ? null : to;
    if (next?.id == state.thread?.id) return;
    state = state.copyWith(thread: next, page: const RoomChatPage(), waiting: true);
    _follow();
    unawaited(load());
  }

  Future<void> pin(bool on) async {
    await _service.pinChat(state.peerId, on);
    if (ref.mounted) {
      state = state.copyWith(
        chat: on ? state.chat.copyWith(pinnedAt: DateTime.now()) : state.chat.copyWith(clearPin: true),
      );
    }
  }

  Future<void> clear() => _service.clearChat(state.peerId);

  Future<void> block(bool on) async {
    await _service.blockDirect(state.peerId, on);
    if (!ref.mounted) return;
    state = state.copyWith(chat: state.chat.copyWith(blocked: on));
    await load();
  }

  Future<void> addBot(Bot bot) async {
    await _service.addBotToSpace(state.chat.spaceId, bot.id);
    await loadAgents();
  }

  Future<void> removeBot(Bot bot) async {
    await _service.removeBotFromSpace(state.chat.spaceId, bot.id);
    await loadAgents();
  }
}

final conversationProvider = NotifierProvider.autoDispose.family<ConversationNotifier, Conversation, ConversationAt>(
  ConversationNotifier.new,
);
