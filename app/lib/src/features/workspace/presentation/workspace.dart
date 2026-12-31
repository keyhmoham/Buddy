import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../data/services/tooti_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/room_message.dart';
import '../../../domain/models/space.dart';
import '../../conversation/presentation/conversation.dart';
import '../../desk/data/tool_pictures.dart';

part 'workspace.freezed.dart';

/// The space a workspace opens with, the room in it ("" for its feed) and the
/// thread of the room ("" for its main one). An id wins over a name, which can
/// change or belong to two of them.
typedef WorkspaceAt = ({String name, String spaceId, String roomId, String threadId});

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

  /// The open thread, "" for the main one of the room.
  String get threadId => talk?.thread?.id ?? '';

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
  final Map<String, RoomThread?> _threads = {};

  /// The room and the thread to open, once they are known.
  late ({String room, String thread}) _wanted = (room: _at.roomId, thread: _at.threadId);

  /// Done once the page shows what it was opened for, or cannot.
  late Future<void> opened;

  TootiService get _service => ref.read(tootiServiceProvider);

  @override
  OpenWorkspace build() {
    ref
      ..watch(accountIdProvider)
      ..onDispose(_silence);
    opened = Future.microtask(_open);
    return OpenWorkspace(name: _at.name);
  }

  Future<void> _open() async {
    if (!ref.mounted) return;
    try {
      final space = await _find(_at.name, _at.spaceId);
      if (space != null && ref.mounted) await _show(space);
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

  Future<void> _show(Workspace space) async {
    state = OpenWorkspace(name: space.name, space: space);
    _follow(space.id);
    await loadRooms();
    if (!ref.mounted || state.spaceId != space.id) return;
    if (state.talk == null) await openAt(_wanted.room, _wanted.thread);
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

  /// Opens the room with this name on the thread it was left on, or the feed.
  void openRoom(String name) {
    final room = state.rooms.where((r) => r.name == name).firstOrNull;
    _enter(room, _threads[room?.id]);
  }

  /// Opens the room and the thread with these ids; "" is the feed, and the main
  /// thread. Once the rooms are known, if they are not yet.
  Future<void> openAt(String room, String thread) async {
    final wanted = _wanted = (room: room, thread: thread);
    if (room == state.roomId && thread == state.threadId) return;
    final found = state.rooms.where((r) => r.id == room).firstOrNull;
    if (found == null) return goHome();
    final to = thread.isEmpty ? null : await _threadOf(room, thread);
    if (ref.mounted && _wanted == wanted) _enter(found, to);
  }

  /// Null when the room has no such thread any more. Where the threads cannot
  /// be read it is taken as it is, without its title.
  Future<RoomThread?> _threadOf(String room, String id) async {
    try {
      final all = await _service.fetchRoomThreads(state.spaceId, room);
      return all.threads.where((t) => t.id == id).firstOrNull;
    } catch (_) {
      return RoomThread(id: id, title: '', roomId: room);
    }
  }

  /// Opens another thread of the open room.
  void openThread(RoomThread to) {
    final room = state.rooms.where((r) => r.id == state.roomId).firstOrNull;
    if (room != null) _enter(room, to.isMain || to.id == room.id ? null : to);
  }

  void _enter(WorkspaceRoom? room, RoomThread? thread) {
    _wanted = (room: room?.id ?? '', thread: thread?.id ?? '');
    final space = state.space;
    if (space == null || room == null) return goHome();
    _threads[room.id] = thread;
    if (room.id == state.roomId && _wanted.thread == state.threadId) return;
    state = state.copyWith(
      talk: (
        chat: ChatSummary(
          spaceId: space.id,
          spaceName: space.name,
          roomId: room.id,
          roomName: room.name,
          role: space.role,
        ),
        thread: thread,
      ),
    );
  }

  void goHome() {
    if (state.talk != null) state = state.copyWith(talk: null);
  }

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
