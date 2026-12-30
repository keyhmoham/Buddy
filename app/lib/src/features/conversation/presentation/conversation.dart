import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_connection.dart';
import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/chats.dart';
import '../../../data/repositories/my_places.dart';
import '../../../data/repositories/read_marks.dart';
import '../../../data/services/tooti_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/receipt.dart';
import '../../../domain/models/room_message.dart';
import '../data/chat_helpers.dart';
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
  bool get withAi => chat.isTooti || (chat.direct && (chat.peer?.isAgent ?? false));

  /// Where how far others have read it is kept (`readMarksProvider`).
  String get readMark => chat.direct ? peerId : roomId;

  /// What the ticks of [m], which the person wrote, are drawn from; null in
  /// their own notes, which nobody else reads.
  Receipt? receiptOf(RoomMessage m) =>
      chat.isTooti ? null : Receipt(chat: readMark, place: Receipt.placeAt(m.createdAt));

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

  TootiService get _service => ref.read(tootiServiceProvider);
  ChatsNotifier get _chats => ref.read(chatsProvider.notifier);
  LiveConnection get _live => ref.read(liveProvider);

  /// Done once the chat's own space is known (its desk, the agents it can
  /// name).
  late final Future<void> bound = _bind();

  @override
  Conversation build() {
    ref.onDispose(_silence);
    unawaited(Future.microtask(_open));
    // A pin or a mute made in the list, or on another device, is this chat's.
    ref.listen(chatsProvider, (_, _) => _listed());
    return Conversation(chat: _at.chat, thread: _at.thread);
  }

  Future<void> _open() async {
    if (!ref.mounted) return;
    unawaited(_showKept());
    await bound;
    if (!ref.mounted) return;
    _follow();
    _meetHelpers();
    await load();
  }

  Future<void> _bind() async {
    if (!_at.chat.direct) return;
    try {
      final chat = await _service.ensureDirectSpace(_at.chat);
      if (ref.mounted) state = state.copyWith(chat: _chats.asListed(chat));
    } catch (_) {
      // The chat works without it.
    }
  }

  void _listed() {
    final chat = _chats.asListed(state.chat);
    if (chat.signature != state.chat.signature) state = state.copyWith(chat: chat);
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
      // That one side read it changes no message: the ticks follow by themselves.
      take: (e) => directReadOf(e) != null,
    );
    void show(RoomChatPage Function(RoomChatPage page) change) {
      final before = state.page, now = change(before);
      state = state.copyWith(page: now);
      if (now.working.isEmpty != before.working.isEmpty) _reader?.overtaken();
    }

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
      if (ref.mounted && state.waiting && room == state.roomId) {
        _othersRead(kept);
        state = state.copyWith(page: kept, waiting: false);
      }
    } catch (_) {
      // Nothing kept: the chat waits for the node.
    }
  }

  Future<RoomChatPage> _fetch({DateTime? before}) => state.chat.direct
      ? _service.fetchDirectChat(state.peerId, before: before)
      : _service.fetchRoomChat(state.chat.spaceId, state.roomId, before: before);

  /// Reads the chat again.
  Future<void> load() async => ref.mounted ? await (_reader?.refresh() ?? _read()) : null;

  Future<void> _read() async {
    final room = state.roomId;
    try {
      final read = await _fetch();
      if (!ref.mounted || room != state.roomId) return;
      _othersRead(read);
      final page = state.page.withNewest(read);
      if (state.waiting || !page.sameAs(state.page)) {
        state = state.copyWith(
          page: page,
          chat: state.chat.copyWith(blocked: read.blocked, canSend: read.canSend),
          waiting: false,
        );
      }
      _presence?.typingWas(page.typing);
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

  /// How far others have read, as [page] says, for the ticks.
  void _othersRead(RoomChatPage page) {
    if (page.peerSeenAt case final at?) {
      ref.read(readMarksProvider.notifier).reach({state.readMark: Receipt.placeAt(at)});
    }
  }

  /// The person has read what is shown: the chat is no longer unread, and the
  /// others see their messages as seen.
  Future<void> markRead() async {
    final Conversation(:chat, :roomId, page: RoomChatPage(:messages)) = state;
    if (messages.isEmpty) return;
    final newest = messages.map((m) => m.createdAt).reduce((a, b) => a.isAfter(b) ? a : b);
    await _chats.markRead(chat, until: newest, room: chat.direct ? '' : roomId);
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

  /// Knows who can be named in the chat, and the apps of its space.
  void _meetHelpers() {
    final chat = state.chat;
    final agent = chat.direct && (chat.peer?.isAgent ?? false) ? chat.peer : null;
    ref.listen(
      chatHelpersProvider((
        space: chat.spaceId,
        invited: chat.direct && !chat.saved,
        agent: agent == null ? null : (id: agent.id, botId: agent.botId),
      )),
      fireImmediately: true,
      (_, now) {
        if (now.value case final helpers?) {
          state = state.copyWith(agents: helpers.agents, apps: helpers.apps, connections: helpers.connections);
        }
      },
    );
  }

  /// An agent or an app came, went or was connected here: the node says so
  /// too, a moment later.
  void helpersChanged() {
    if (!ref.mounted) return;
    ref
      ..invalidate(spaceBotsProvider(state.chat.spaceId))
      ..invalidate(spaceConnectionsProvider(state.chat.spaceId));
  }

  void typing() => unawaited(
    (state.chat.direct
            ? _service.directTyping(state.peerId)
            : _service.setTyping(state.chat.spaceId, state.roomId, true))
        .catchError((_) {}),
  );

  Future<void> edit(RoomMessage m, String body) async {
    await (state.chat.direct ? _service.editDirectMessage(m.id, body) : _service.editRoomMessage(m.id, body));
    await _changed();
  }

  Future<void> delete(RoomMessage m) async {
    await (state.chat.direct
        ? _service.deleteDirectMessage(m.id)
        : _service.deleteRoomMessage(state.chat.spaceId, m.id));
    await _changed();
  }

  /// A message is not what it was: the chat shows it, and so does its row.
  Future<void> _changed() async {
    if (ref.mounted) unawaited(_chats.reread(state.chat));
    await load();
  }

  void openThread(RoomThread to) {
    final next = to.isMain || to.id == state.chat.roomId ? null : to;
    if (next?.id == state.thread?.id) return;
    state = state.copyWith(thread: next, page: const RoomChatPage(), waiting: true);
    _follow();
    unawaited(load());
  }

  Future<void> pin(bool on) => _chats.pin(state.chat, pinned: on);

  /// Deletes the chat for the person only.
  Future<void> clear() => _chats.delete(state.chat);

  Future<void> block(bool on) async {
    await _service.blockDirect(state.peerId, on);
    if (!ref.mounted) return;
    state = state.copyWith(chat: state.chat.copyWith(blocked: on));
    await load();
  }

  Future<void> addBot(Bot bot) async {
    await _service.addBotToSpace(state.chat.spaceId, bot.id);
    helpersChanged();
  }

  Future<void> removeBot(Bot bot) async {
    await _service.removeBotFromSpace(state.chat.spaceId, bot.id);
    helpersChanged();
  }
}

final conversationProvider = NotifierProvider.autoDispose.family<ConversationNotifier, Conversation, ConversationAt>(
  ConversationNotifier.new,
);
