import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/space.dart';
import '../../../data/repositories/my_bots.dart';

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
  final List<LiveReader> _readers = [];
  Timer? _typingEnds;

  BuddyService get _service => ref.read(buddyServiceProvider);

  @override
  Chats build() {
    final me = ref.watch(accountIdProvider);
    final live = ref.watch(liveProvider);
    LiveReader reader(LiveInterest interest, Future<void> Function() read) => LiveReader(
      live,
      interest,
      () async {
        try {
          await read();
        } catch (e) {
          if (ref.mounted) _failed(e);
        }
      },
      unheard: const Duration(seconds: 8),
      rest: const Duration(seconds: 1),
    );
    final projects = reader(const LiveInterest({'room', 'rooms', 'space', 'members', 'work'}), _readProjects);
    _readers
      ..clear()
      ..addAll([
        projects,
        reader(const LiveInterest({'direct'}), _readDirect),
        reader(const LiveInterest({'notification_prefs'}), _readMuted),
      ]);
    final typing = live.listen(const LiveInterest({'direct_typing'}), (e) {
      if (!e.isEverything) _typing(e.id, e.data['typing'] == true);
    });
    final answers = live.listen(const LiveInterest({'answers'}), (e) {
      if (!e.isEverything) _patchDirect((c) => e.people.contains(c.peer?.id), (c) => c.copyWith(working: (e.data['writers'] as List? ?? const []).isNotEmpty));
    });
    // Which projects are pinned is kept with the person.
    final pins = live.listen(LiveInterest(const {'metadata'}, among: {me}), (e) {
      if (!e.isEverything) unawaited(projects.refresh());
    });
    ref
      ..onDispose(pins.cancel)
      ..onDispose(typing.cancel)
      ..onDispose(answers.cancel)
      ..onDispose(() {
        _typingEnds?.cancel();
        for (final r in _readers) {
          r.close();
        }
      });
    ref.listen(myBotsProvider, (_, mine) {
      if (mine.value case final bots?) state = state.copyWith(agents: _agentsOf(bots));
    });
    unawaited(Future.microtask(() {
      unawaited(_showLastVisit());
      unawaited(refresh());
    }));
    return Chats(agents: _agentsOf(ref.read(myBotsProvider).value ?? const []));
  }

  /// Reads everything again.
  Future<void> refresh() => Future.wait([for (final r in _readers) r.refresh(), ref.read(myBotsProvider.notifier).refresh()]);

  Future<void> _readDirect() async {
    final direct = await _service.fetchChats();
    if (!ref.mounted) return;
    _show(state.copyWith(direct: _same(state.direct, direct)));
    if (direct.any((c) => c.typing)) _typingLasts();
  }

  Future<void> _readProjects() async {
    final projects = await _service.fetchProjectChats();
    if (ref.mounted) _show(state.copyWith(projects: _same(state.projects, projects)));
  }

  Future<void> _readMuted() async {
    final prefs = await _service.notifyPrefs();
    if (!ref.mounted) return;
    Set<String> ids(String key) => {for (final id in prefs[key] as List? ?? const []) '$id'};
    state = state.copyWith(mutedPeers: ids('muted_peers'), mutedSpaces: ids('muted_spaces'));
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
      if (ref.mounted && state.loading) _show(state.copyWith(direct: direct, projects: projects, agents: _agentsOf(bots)));
    } catch (_) {
      // Nothing is kept yet.
    }
  }

  void _show(Chats chats) => state = chats.copyWith(loading: false, error: null);

  /// What was read before stays; only an empty list says what went wrong.
  void _failed(Object e) {
    final empty = state.direct.isEmpty && state.projects.isEmpty;
    state = state.copyWith(loading: false, error: empty ? '$e' : null);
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

  void _typing(String peer, bool on) {
    _patchDirect((c) => c.peer?.id == peer, (c) => c.copyWith(typing: on));
    if (on) _typingLasts();
  }

  /// The node does not say when someone just stops typing.
  void _typingLasts() {
    _typingEnds?.cancel();
    _typingEnds = Timer(const Duration(seconds: 7), () => _patchDirect((c) => c.typing, (c) => c.copyWith(typing: false)));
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
  Future<void> mute(ChatSummary chat, {required bool muted}) {
    Set<String> changed(Set<String> ids, String id) => muted ? {...ids, id} : ids.difference({id});
    state = chat.direct
        ? state.copyWith(mutedPeers: changed(state.mutedPeers, chat.peer?.id ?? ''))
        : state.copyWith(mutedSpaces: changed(state.mutedSpaces, chat.spaceId));
    return _change(() => _service.setMuted(chat, muted));
  }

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
