import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';
import '../../../domain/models/space.dart';
import '../../conversation/presentation/conversation.dart';
import '../../desk/data/tool_pictures.dart';

part 'workspace.freezed.dart';

/// The space a workspace opens with, and the room in it. An id wins over a
/// name, which can change or belong to two of them.
typedef WorkspaceAt = ({String name, String spaceId, String room, String roomId});

/// A space on the workspace page, with the room that is open in it.
@freezed
abstract class OpenWorkspace with _$OpenWorkspace {
  const factory OpenWorkspace({
    /// The name to show until [space] is known.
    required String name,
    Workspace? space,
    @Default([]) List<WorkspaceRoom> rooms,

    /// The conversation of the open room; null on the feed of the space.
    ConversationAt? talk,

    /// The agents and apps that are in the space.
    @Default([]) List<Bot> spaceBots,

    /// Which apps of the space each person connects with an own account, and
    /// whether this person has, by bot.
    @Default({}) SpaceConnections connections,
  }) = _OpenWorkspace;

  const OpenWorkspace._();

  /// What the library calls the feed of the space.
  static const hall = 'Hall room';

  /// "" until the space is known.
  String get spaceId => space?.id ?? '';

  /// The open room, "" on the feed.
  String get roomId => talk?.chat.roomId ?? '';

  /// Null on the feed.
  String? get room => talk?.chat.roomName;
  List<String> get roomNames => [hall, for (final r in rooms) r.name];
}

/// Opens spaces and rooms on the workspace page and keeps what is around the
/// conversation: rooms, agents, apps. The conversation itself is a
/// `conversationProvider`.
class WorkspaceNotifier extends Notifier<OpenWorkspace> {
  WorkspaceNotifier(this._at);

  final WorkspaceAt _at;
  final List<LiveReader> _readers = [];
  List<ProviderSubscription<Object?>> _helpers = const [];

  /// The thread each room was left on.
  final Map<String, RoomThread> _threads = {};

  BuddyService get _service => ref.read(buddyServiceProvider);

  @override
  OpenWorkspace build() {
    ref
      ..watch(accountIdProvider)
      ..onDispose(_silence);
    unawaited(Future.microtask(_open));
    return OpenWorkspace(name: _at.name);
  }

  Future<void> _open() async {
    if (!ref.mounted) return;
    try {
      final space = await _find(_at.name, _at.spaceId);
      if (space != null && ref.mounted) await _show(space, room: _at.room, roomId: _at.roomId);
    } catch (_) {
      // The page keeps the name it was opened with.
    }
  }

  /// The space with this id, else with this name. The person's own space
  /// stands in for a name that is not there, never for an id.
  Future<Workspace?> _find(String name, String id) async {
    final spaces = await ref.read(mySpacesProvider.future);
    if (id.trim().isNotEmpty) {
      return spaces.where((s) => s.id == id).firstOrNull ??
          // The list can be older than the space.
          await _service.fetchSpace(id);
    }
    return spaces.where((s) => s.name == name).firstOrNull ??
        spaces.where((s) => s.home).firstOrNull ??
        spaces.firstOrNull;
  }

  Future<void> _show(Workspace space, {String room = '', String roomId = ''}) async {
    state = OpenWorkspace(name: space.name, space: space);
    _follow(space.id);
    await loadRooms();
    if (!ref.mounted || state.spaceId != space.id) return;
    final open = state.rooms.where((r) => roomId.isNotEmpty ? r.id == roomId : r.name == room).firstOrNull;
    if (open != null && state.talk == null) openRoom(open.name);
  }

  void _silence() {
    for (final r in _readers) {
      r.close();
    }
    _readers.clear();
    for (final h in _helpers) {
      h.close();
    }
    _helpers = const [];
  }

  /// Hears of what changes around the conversation.
  void _follow(String space) {
    _silence();
    final live = ref.read(liveProvider);
    LiveReader reader(Set<String> topics, Future<void> Function() read) =>
        LiveReader(live, LiveInterest(topics, space: space), read, unheard: const Duration(minutes: 1));
    _readers.addAll([
      reader(const {'space'}, loadSpace),
      reader(const {'rooms'}, loadRooms),
    ]);
    _helpers = [
      ref.listen<AsyncValue<List<Bot>>>(spaceBotsProvider(space), fireImmediately: true, (_, now) {
        if (now.value case final bots?) {
          ref.read(toolPicturesProvider.notifier).remember({for (final b in bots) b.id: b.avatar});
          state = state.copyWith(spaceBots: bots);
        }
      }),
      ref.listen<AsyncValue<SpaceConnections>>(spaceConnectionsProvider(space), fireImmediately: true, (_, now) {
        if (now.value case final connections?) state = state.copyWith(connections: connections);
      }),
    ];
  }

  /// Reads something of the space on screen and puts it there, unless another
  /// space was opened meanwhile.
  Future<void> _put<T>(Future<T> Function(String space) read, OpenWorkspace Function(T value) change) async {
    if (!ref.mounted || state.spaceId.isEmpty) return;
    final space = state.spaceId;
    try {
      final value = await read(space);
      if (ref.mounted && space == state.spaceId) state = change(value);
    } catch (_) {
      // What is on the screen stays.
    }
  }

  Future<void> loadSpace() => _put(_service.fetchSpace, (space) => state.copyWith(space: space, name: space.name));

  Future<void> loadRooms() => _put(_service.fetchRoomsForSpace, (rooms) => state.copyWith(rooms: rooms));

  /// An agent or an app came, went or was connected here: the node says so
  /// too, a moment later.
  void helpersChanged() {
    if (!ref.mounted) return;
    ref
      ..invalidate(spaceBotsProvider(state.spaceId))
      ..invalidate(spaceConnectionsProvider(state.spaceId));
  }

  // ---- what the person does ----

  /// Opens the room with this name, or the feed.
  void openRoom(String name) {
    final space = state.space;
    final room = state.rooms.where((r) => r.name == name).firstOrNull;
    if (space == null || room == null) return goHome();
    if (room.id == state.roomId) return;
    state = state.copyWith(
      talk: (
        chat: ChatSummary(
          spaceId: space.id,
          spaceName: space.name,
          roomId: room.id,
          roomName: room.name,
          role: space.role,
        ),
        thread: _threads[room.id],
      ),
    );
  }

  /// The person went to another thread of the open room: it opens there again.
  void threadOpened(RoomThread thread) => _threads[state.roomId] = thread;

  void goHome() => state = state.copyWith(talk: null);

  /// Reads the space another workspace opens with, before this one leaves the
  /// screen; [show] puts it there. Null when it is the one that is open.
  Future<Workspace?> next(String name, {String spaceId = ''}) async {
    final space = await _find(name, spaceId).then<Workspace?>((s) => s, onError: (_) => null);
    return space?.id == state.spaceId ? null : space;
  }

  Future<void> show(Workspace space) => _show(space);

  Future<void> addBot(Bot bot) async {
    await _service.addBotToSpace(state.spaceId, bot.id);
    helpersChanged();
  }

  Future<void> removeBot(Bot bot) async {
    await _service.removeBotFromSpace(state.spaceId, bot.id);
    helpersChanged();
  }

  Future<void> createRoom({
    required String name,
    required String purpose,
    required String icon,
    required String color,
  }) async {
    await _service.createRoom(state.spaceId, name, '', purpose: purpose, icon: icon, color: color);
    await loadRooms();
  }
}

final workspaceProvider = NotifierProvider.autoDispose.family<WorkspaceNotifier, OpenWorkspace, WorkspaceAt>(
  WorkspaceNotifier.new,
);
