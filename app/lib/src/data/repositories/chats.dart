import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/live/live_event.dart';
import '../../core/live/live_reader.dart';
import '../../core/live/wanted.dart';
import '../../domain/models/bot.dart';
import '../../domain/models/chat_summary.dart';
import '../../domain/models/space.dart';
import '../providers.dart';
import '../services/tooti_service.dart';
import 'my_bots.dart';
import 'notify_prefs.dart';
import 'read_marks.dart';

part 'chats.freezed.dart';

/// Decillion's own chats: with people, with agents, and one per project. The
/// chats of other messengers are the `MessengerRepository`'s.
@freezed
abstract class Chats with _$Chats {
  factory Chats({
    @Default([]) List<ChatSummary> direct,
    @Default([]) List<ChatSummary> projects,

    /// The person's agents by bot id and by account id, so a row shows the
    /// same face as the open chat.
    @Default({}) Map<String, Bot> agents,

    /// Nothing is known yet, not even from the last visit.
    @Default(true) bool loading,

    /// Why nothing could be read; null while there is something to show.
    String? error,
  }) = _Chats;

  Chats._();

  @override
  late final List<ChatSummary> all = [...direct, ...projects];

  /// The chat whose [ChatSummary.id] is [id]; null when the person has none.
  ChatSummary? of(String id) => all.where((c) => c.id == id).firstOrNull;

  /// The agent behind a direct chat, when the person owns it.
  Bot? agentOf(ChatSummary chat) => switch (chat.peer) {
    final peer? when peer.isAgent => agents[peer.botId] ?? agents[peer.id],
    _ => null,
  };
}

/// Keeps the person's chats as they are on the node (each part is read again
/// only when the node says that it changed), and does what the person does to
/// one: the list, the open chat and the profiles all pin, mute, read and delete
/// through here, and all show what is here.
class ChatsNotifier extends Notifier<Chats> {
  late LiveReader _directReader, _projectsReader;
  Timer? _typingEnds;

  /// The two parts as the node has them. What is shown is made of them and of
  /// what the person asked for ([_shown]); only [_show] shows anything.
  List<ChatSummary> _direct = const [], _projects = const [];

  /// What the person asked for and the node has not agreed to yet, by
  /// [ChatSummary.id]: a pin (null time: let go), up to when a chat is read,
  /// and up to when it is deleted.
  late final _pins = Wanted<String, ({DateTime? at})>(_show);
  late final _reads = Wanted<String, ({DateTime at, String room})>(_show);
  late final _deletes = Wanted<String, DateTime>(_show);

  /// When the node last agreed to something: a list asked for before that does
  /// not have it yet.
  DateTime _agreedAt = _never;
  static final _never = DateTime.fromMillisecondsSinceEpoch(0);

  /// The parts that were read at least once, well or not, and why the last
  /// read of one failed.
  final Set<String> _ended = {};
  final Map<String, Object> _failed = {};

  TootiService get _service => ref.read(tootiServiceProvider);

  @override
  Chats build() {
    final me = ref.watch(accountIdProvider);
    _directReader = _keep(
      'direct',
      () => _service.fetchChats(),
      (chats) => _direct = chats,
      const LiveInterest({'direct'}),
      carried: (e) => _directRead(me, e),
    );
    _projectsReader = _keep(
      'projects',
      () => _service.fetchProjectChats(),
      (chats) => _projects = chats,
      // `seen`: the person read one on another device.
      const LiveInterest({'room', 'rooms', 'space', 'members', 'work', 'seen'}),
    );
    // Hears who read what from the moment there is a list.
    ref.read(readMarksProvider.notifier);
    ref
      ..hear(const LiveInterest({'direct_typing'}), (e) => _typing(e.id, e.data['typing'] == true))
      ..hear(const LiveInterest({'answers'}), (e) => _working(me, e))
      // Which projects are pinned is kept with the person.
      ..hear(LiveInterest(const {'metadata'}, among: {me}), (_) => unawaited(_projectsReader.refresh()))
      ..onDispose(() => _typingEnds?.cancel());
    ref
      ..listen(myBotsProvider, (_, mine) {
        if (mine.value case final bots?) state = state.copyWith(agents: _agentsOf(bots));
      })
      ..listen(notifyPrefsProvider, (_, _) => _show());
    unawaited(Future.microtask(_showLastVisit));
    return Chats(agents: _agentsOf(ref.read(myBotsProvider).value ?? const []));
  }

  /// Reads one part now and whenever it changes, and shows it.
  LiveReader _keep(
    String part,
    Future<List<ChatSummary>> Function() read,
    void Function(List<ChatSummary> chats) take,
    LiveInterest interest, {
    bool Function(LiveEvent event)? carried,
  }) {
    late final LiveReader reader;
    return reader = ref.keepRead(
      () async {
        List<ChatSummary>? chats;
        final asked = DateTime.now();
        try {
          chats = await read();
          _failed.remove(part);
        } catch (e) {
          _failed[part] = e;
        }
        if (!ref.mounted) return;
        _ended.add(part);
        if (chats != null) {
          // One that was on its way while the node agreed to a change may lack
          // it: what is there stands, and the list is read once more.
          asked.isBefore(_agreedAt) ? reader.overtaken() : take(chats);
          if (chats.any((c) => c.typing)) _typingLasts();
        }
        _show();
      },
      interest,
      unheard: const Duration(seconds: 8),
      rest: const Duration(seconds: 1),
      take: carried,
    );
  }

  /// Reads the lists again.
  Future<void> refresh() => Future.wait([_directReader.refresh(), _projectsReader.refresh()]);

  /// Reads the list that has [chat] again: the person changed or deleted a
  /// message in it, which may be the one its row shows.
  Future<void> reread(ChatSummary chat) => (chat.direct ? _directReader : _projectsReader).refresh();

  /// The lists as they were on the last visit (offline cache), until the node
  /// answers.
  Future<void> _showLastVisit() async {
    try {
      final (direct, projects, bots) = await (
        _service.fromCache(_service.fetchChats),
        _service.fromCache(_service.fetchProjectChats).catchError((_) => const <ChatSummary>[]),
        _service.fromCache(() => _service.fetchBots(limit: 200)).catchError((_) => const <Bot>[]),
      ).wait;
      if (!ref.mounted || !state.loading) return;
      _direct = direct;
      _projects = projects;
      state = state.copyWith(agents: _agentsOf(bots));
      _show();
    } catch (_) {
      // Nothing is kept yet.
    }
  }

  /// Shows the chats as they are now. The list is empty only once both parts
  /// said so, and only an empty one says what went wrong.
  void _show() {
    if (!ref.mounted) return;
    final prefs = ref.read(notifyPrefsProvider).value ?? const NotifyPrefs();
    final direct = [for (final c in _direct) ?_shown(c, prefs)],
        projects = [for (final c in _projects) ?_shown(c, prefs)];
    final empty = direct.isEmpty && projects.isEmpty;
    final loading = empty && _ended.length < 2;
    final trouble = empty && !loading ? _failed.values.firstOrNull : null;
    state = state.copyWith(
      direct: _same(state.direct, direct),
      projects: _same(state.projects, projects),
      loading: loading,
      error: trouble == null ? null : '$trouble',
    );
  }

  /// [chat] with what the person asked for; null when they are deleting it.
  ChatSummary? _shown(ChatSummary chat, NotifyPrefs prefs) {
    final pin = _pins[chat.id], read = _reads[chat.id], deleted = _deletes[chat.id];
    final muted = prefs.mutes(chat);
    if (deleted != null && !chat.spokeAfter(deleted)) return null;
    if (pin == null && read == null && !muted) return chat;
    return chat.copyWith(
      pinnedAt: pin?.at,
      clearPin: pin != null && pin.at == null,
      unread: read != null && !chat.spokeAfter(read.at) ? 0 : null,
      muted: muted,
    );
  }

  /// [before] when nothing a row shows differs, so no row is built again.
  static List<ChatSummary> _same(List<ChatSummary> before, List<ChatSummary> now) =>
      listEquals([for (final c in before) c.signature], [for (final c in now) c.signature]) ? before : now;

  static Map<String, Bot> _agentsOf(List<Bot> bots) => {
    for (final b in bots)
      if (b.isAgent) ...{if (b.id.isNotEmpty) b.id: b, if (b.accountId.isNotEmpty) b.accountId: b},
  };

  void _patchDirect(bool Function(ChatSummary c) which, ChatSummary Function(ChatSummary c) change) {
    _direct = [for (final c in _direct) which(c) ? change(c) : c];
    _show();
  }

  /// An agent is at work in the conversation of [e], or no longer.
  void _working(String me, LiveEvent e) {
    final on = e.writers.isNotEmpty;
    bool changes(ChatSummary c) => e.isBetween(me, c.peer?.id ?? '') && c.working != on;
    if (!_direct.any(changes)) return;
    _patchDirect(changes, (c) => c.copyWith(working: on));
    _directReader.overtaken();
  }

  void _typing(String peer, bool on) {
    _patchDirect((c) => c.peer?.id == peer, (c) => c.copyWith(typing: on));
    if (on) _typingLasts();
  }

  /// The node does not say when someone just stops typing.
  void _typingLasts() {
    _typingEnds?.cancel();
    _typingEnds = Timer(
      const Duration(seconds: 7),
      () => _patchDirect((c) => c.typing, (c) => c.copyWith(typing: false)),
    );
  }

  // ---- what the person does to a chat ----
  //
  // Each shows at once wherever the chat is shown, and shows the node's word
  // again when the node refuses, which it throws.

  /// Pins [chat] to the top of the list, or lets it go.
  Future<void> pin(ChatSummary chat, {required bool pinned}) => _ask(
    _pins,
    chat,
    (at: pinned ? DateTime.now() : null),
    send: (pin) => _service.setPinned(chat, pin.at != null),
    change: (c, pin) => c.copyWith(pinnedAt: pin.at, clearPin: pin.at == null),
  );

  /// Turns the notifications of [chat] off or on.
  Future<void> mute(ChatSummary chat, {required bool muted}) =>
      ref.read(notifyPrefsProvider.notifier).mute(chat, muted: muted);

  /// Marks [chat] read up to [until], else up to its last message. In a project
  /// [room] is the room or thread that was read, else the one last written in.
  Future<void> markRead(ChatSummary chat, {DateTime? until, String room = ''}) => _ask(
    _reads,
    chat,
    (at: until ?? chat.updatedAt ?? DateTime.now(), room: room.isEmpty && !chat.direct ? chat.roomId : room),
    send: (read) => _service.markChatRead(chat, read.at, room: read.room),
    change: (c, read) => _readUpTo(c, read.at),
  );

  static ChatSummary _readUpTo(ChatSummary chat, DateTime at) => chat.spokeAfter(at) ? chat : chat.copyWith(unread: 0);

  /// A direct chat was only read: by its other side, which the ticks follow by
  /// themselves, or by the person on another device. False when that leaves
  /// something to ask the node.
  bool _directRead(String me, LiveEvent e) {
    final read = directReadOf(e);
    if (read == null) return false;
    if (read.by != me) return true;
    final chat = _direct.where((c) => c.peer?.id == read.peer).firstOrNull;
    if (chat == null || chat.spokeAfter(read.at)) return false;
    if (chat.unread > 0) _patchDirect((c) => c.id == chat.id, (c) => c.copyWith(unread: 0));
    return true;
  }

  /// Deletes a direct chat for the person only. It is back when someone writes
  /// in it again.
  Future<void> delete(ChatSummary chat) => _ask(
    _deletes,
    chat,
    DateTime.now(),
    send: (_) => _service.clearChat(chat.id),
    change: (c, until) => c.spokeAfter(until) ? c : null,
  );

  Future<void> _ask<V extends Object>(
    Wanted<String, V> wanted,
    ChatSummary chat,
    V value, {
    required Future<void> Function(V value) send,
    required ChatSummary? Function(ChatSummary known, V value) change,
  }) async {
    // What was asked for is seen through, also when its page has closed.
    final alive = ref.keepAlive();
    try {
      await wanted.ask(
        chat.id,
        value,
        send: send,
        agreed: (value) {
          if (!ref.mounted) return;
          List<ChatSummary> changed(List<ChatSummary> chats) => [
            for (final c in chats) ?(c.id == chat.id ? change(c, value) : c),
          ];
          _direct = changed(_direct);
          _projects = changed(_projects);
          _agreedAt = DateTime.now();
        },
      );
    } finally {
      alive.close();
    }
  }

  /// [chat], which a page opened with, as the list has it: whether it is
  /// pinned and muted. One the list does not have keeps what it came with.
  ChatSummary asListed(ChatSummary chat) {
    final listed = state.of(chat.id);
    if (listed != null) return chat.copyWith(pinnedAt: listed.pinnedAt, clearPin: !listed.pinned, muted: listed.muted);
    final pin = _pins[chat.id];
    return pin == null ? chat : chat.copyWith(pinnedAt: pin.at, clearPin: pin.at == null);
  }

  /// The direct chat with [peer], begun if there is none.
  Future<ChatSummary> openDirect(String peer) => _service.openDirect(peer);

  Future<Workspace> createRoom(String name) => _service.createSpace(name, '');
}

final chatsProvider = NotifierProvider.autoDispose<ChatsNotifier, Chats>(ChatsNotifier.new);
