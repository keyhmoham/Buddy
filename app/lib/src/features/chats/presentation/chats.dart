import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../data/repositories/notify_prefs.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/space.dart';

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

    /// The accounts and the spaces whose notifications are off.
    @Default({}) Set<String> mutedPeers,
    @Default({}) Set<String> mutedSpaces,

    /// Nothing is known yet, not even from the last visit.
    @Default(true) bool loading,

    /// Why nothing could be read; null while there is something to show.
    String? error,
  }) = _Chats;

  Chats._();

  @override
  late final List<ChatSummary> all = [
    for (final c in direct) mutedPeers.contains(c.peer?.id) ? c.copyWith(muted: true) : c,
    for (final c in projects) mutedSpaces.contains(c.spaceId) ? c.copyWith(muted: true) : c,
  ];

  /// The agent behind a direct chat, when the person owns it.
  Bot? agentOf(ChatSummary chat) => switch (chat.peer) {
    final peer? when peer.isAgent => agents[peer.botId] ?? agents[peer.id],
    _ => null,
  };
}

/// Keeps the chat list as it is on the node: each part is read again only
/// when the node says that it changed.
class ChatsNotifier extends Notifier<Chats> {
  late LiveReader _direct, _projects;
  Timer? _typingEnds;

  /// The parts that were read at least once, well or not, and why the last
  /// read of one failed.
  final Set<String> _ended = {};
  final Map<String, Object> _failed = {};

  BuddyService get _service => ref.read(buddyServiceProvider);

  @override
  Chats build() {
    final me = ref.watch(accountIdProvider);
    _direct = _keep('direct', _readDirect, const LiveInterest({'direct'}));
    _projects = _keep('projects', _readProjects, const LiveInterest({'room', 'rooms', 'space', 'members', 'work'}));
    ref
      ..hear(const LiveInterest({'direct_typing'}), (e) => _typing(e.id, e.data['typing'] == true))
      ..hear(const LiveInterest({'answers'}), (e) => _working(me, e))
      // Which projects are pinned is kept with the person.
      ..hear(LiveInterest(const {'metadata'}, among: {me}), (_) => unawaited(_projects.refresh()))
      ..onDispose(() => _typingEnds?.cancel());
    ref
      ..listen(myBotsProvider, (_, mine) {
        if (mine.value case final bots?) state = state.copyWith(agents: _agentsOf(bots));
      })
      ..listen(notifyPrefsProvider, (_, prefs) {
        if (prefs.value case final p?) state = state.copyWith(mutedPeers: p.mutedPeers, mutedSpaces: p.mutedSpaces);
      });
    unawaited(Future.microtask(_showLastVisit));
    final prefs = ref.read(notifyPrefsProvider).value ?? const NotifyPrefs();
    return Chats(
      agents: _agentsOf(ref.read(myBotsProvider).value ?? const []),
      mutedPeers: prefs.mutedPeers,
      mutedSpaces: prefs.mutedSpaces,
    );
  }

  /// Reads one part now and whenever it changes, and shows it.
  LiveReader _keep(String part, Future<Chats Function(Chats)> Function() read, LiveInterest interest) => ref.keepRead(
    () async {
      Chats Function(Chats)? change;
      try {
        change = await read();
        _failed.remove(part);
      } catch (e) {
        _failed[part] = e;
      }
      if (!ref.mounted) return;
      _ended.add(part);
      _show(change?.call(state) ?? state);
    },
    interest,
    unheard: const Duration(seconds: 8),
    rest: const Duration(seconds: 1),
  );

  /// Reads the lists again.
  Future<void> refresh() => Future.wait([_direct.refresh(), _projects.refresh()]);

  Future<Chats Function(Chats)> _readDirect() async {
    final direct = await _service.fetchChats();
    if (ref.mounted && direct.any((c) => c.typing)) _typingLasts();
    return (Chats now) => now.copyWith(direct: _same(now.direct, direct));
  }

  Future<Chats Function(Chats)> _readProjects() async {
    final projects = await _service.fetchProjectChats();
    return (Chats now) => now.copyWith(projects: _same(now.projects, projects));
  }

  /// The lists as they were on the last visit (offline cache), until the node
  /// answers.
  Future<void> _showLastVisit() async {
    try {
      final (direct, projects, bots) = await (
        _service.fromCache(_service.fetchChats),
        _service.fromCache(_service.fetchProjectChats).catchError((_) => const <ChatSummary>[]),
        _service.fromCache(() => _service.fetchBots(limit: 200)).catchError((_) => const <Bot>[]),
      ).wait;
      if (ref.mounted && state.loading) {
        _show(state.copyWith(direct: direct, projects: projects, agents: _agentsOf(bots)));
      }
    } catch (_) {
      // Nothing is kept yet.
    }
  }

  /// Shows [chats]. The list is empty only once both parts said so, and only
  /// an empty one says what went wrong.
  void _show(Chats chats) {
    final empty = chats.direct.isEmpty && chats.projects.isEmpty;
    final loading = empty && _ended.length < 2;
    final trouble = empty && !loading ? _failed.values.firstOrNull : null;
    state = chats.copyWith(loading: loading, error: trouble == null ? null : '$trouble');
  }

  /// [before] when nothing a row shows differs, so no row is built again.
  static List<ChatSummary> _same(List<ChatSummary> before, List<ChatSummary> now) =>
      listEquals([for (final c in before) c.signature], [for (final c in now) c.signature]) ? before : now;

  static Map<String, Bot> _agentsOf(List<Bot> bots) => {
    for (final b in bots)
      if (b.isAgent) ...{if (b.id.isNotEmpty) b.id: b, if (b.accountId.isNotEmpty) b.accountId: b},
  };

  void _patchDirect(bool Function(ChatSummary c) which, ChatSummary Function(ChatSummary c) change) {
    state = state.copyWith(direct: _same(state.direct, [for (final c in state.direct) which(c) ? change(c) : c]));
  }

  /// An agent is at work in the conversation of [e], or no longer.
  void _working(String me, LiveEvent e) {
    final on = e.writers.isNotEmpty;
    bool changes(ChatSummary c) => e.isBetween(me, c.peer?.id ?? '') && c.working != on;
    if (!state.direct.any(changes)) return;
    _patchDirect(changes, (c) => c.copyWith(working: on));
    _direct.overtaken();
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

  /// Pins [chat] to the top of the list, or lets it go. The row changes at
  /// once and goes back when the node refuses, which this throws.
  Future<void> pin(ChatSummary chat, {required bool pinned}) {
    List<ChatSummary> changed(List<ChatSummary> chats) => [
      for (final c in chats)
        c.key != chat.key ? c : (pinned ? c.copyWith(pinnedAt: DateTime.now()) : c.copyWith(clearPin: true)),
    ];
    state = state.copyWith(direct: changed(state.direct), projects: changed(state.projects));
    return _change(() => _service.setPinned(chat, pinned));
  }

  /// Turns the notifications of [chat] off or on, like [pin].
  Future<void> mute(ChatSummary chat, {required bool muted}) =>
      ref.read(notifyPrefsProvider.notifier).mute(chat, muted: muted);

  /// Deletes a direct chat for the person only.
  Future<void> clear(ChatSummary chat) => _change(() => _service.clearChat(chat.peer?.id ?? chat.roomId));

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } finally {
      if (ref.mounted) await refresh();
    }
  }

  /// The direct chat with [peer], begun if there is none.
  Future<ChatSummary> openDirect(String peer) => _service.openDirect(peer);

  Future<Workspace> createRoom(String name) => _service.createSpace(name, '');
}

final chatsProvider = NotifierProvider.autoDispose<ChatsNotifier, Chats>(ChatsNotifier.new);
