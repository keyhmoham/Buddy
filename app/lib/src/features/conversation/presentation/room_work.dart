import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/services/tooti_service.dart';
import '../../../domain/models/room_work.dart';

part 'room_work.freezed.dart';

/// A room, or one of its threads, of a space.
typedef RoomPlace = ({String space, String room});

/// The agent work of one room.
@freezed
abstract class RoomWork with _$RoomWork {
  const factory RoomWork({
    @Default([]) List<WorkRun> live,

    /// What waits to run.
    @Default([]) List<WorkRun> queued,

    /// What ran, newest first.
    @Default([]) List<WorkEntry> history,

    /// What the agents wait for the person to answer.
    @Default([]) List<AgentQuestion> questions,

    /// Who works now, and the answer each is writing.
    @Default([]) List<LiveActivity> activity,

    /// The work is being stopped.
    @Default(false) bool stopping,

    /// Runs whose trouble the person has put away.
    @Default({}) Set<String> dismissed,
  }) = _RoomWork;

  const RoomWork._();

  /// Agents are on it: something runs or waits to run.
  bool get busy => live.isNotEmpty || queued.isNotEmpty;

  /// Agents running now (not interrupted ones).
  List<WorkRun> get running => [
    for (final r in live)
      if (!r.blocked) r,
  ];

  /// The answer an agent is writing right now, if any.
  LiveActivity? get drafting => activity.where((a) => a.draft.trim().isNotEmpty).firstOrNull;

  /// The run that was interrupted.
  WorkRun? get interrupted => live.where((r) => r.blocked && !dismissed.contains(r.runId)).lastOrNull;

  /// The last run, when it failed and nothing ran after it.
  WorkEntry? get failure {
    if (busy) return null;
    final last = history.where((e) => e.kind != 'accepted').firstOrNull;
    return last != null && last.failed && !dismissed.contains(last.runId) ? last : null;
  }
}

/// Follows the agent work of one room. Stops, retries and answers go through
/// it too.
class RoomWorkNotifier extends Notifier<RoomWork> {
  RoomWorkNotifier(this._place);

  final RoomPlace _place;
  late LiveReader _reader;

  TootiService get _service => ref.read(tootiServiceProvider);

  @override
  RoomWork build() {
    final (:space, :room) = _place;
    _reader = ref.keepRead(
      _read,
      LiveInterest(const {'work', 'asks'}, space: space, room: room),
      unheard: const Duration(seconds: 3),
    );
    ref
      ..onDispose(ref.watch(liveProvider).watch(room))
      ..hear(LiveInterest(const {'activity'}, room: room), (e) => _write(e.writers));
    return const RoomWork();
  }

  void _write(Iterable<LiveWriter> writers) => state = state.copyWith(
    activity: [for (final w in writers) LiveActivity(agent: w.agent, detail: w.detail, draft: w.text)],
  );

  Future<void> _read() async {
    try {
      final (work, questions) = await (
        _service.roomWork(_place.space),
        _service.agentQuestions(_place.space).catchError((_) => <AgentQuestion>[]),
      ).wait;
      if (!ref.mounted) return;
      final room = _place.room;
      state = state.copyWith(
        live: [...work.live.where((r) => r.roomId == room)],
        queued: [...work.queued.where((r) => r.roomId == room)],
        history: [...work.entries.where((e) => e.roomId == room)],
        questions: [...questions.where((q) => q.roomId == room)],
      );
      if (!state.busy) state = state.copyWith(activity: const []);
    } catch (_) {
      // The chat works without the view of its work.
    }
  }

  /// Stops every run of this room, those that wait included. Returns the first
  /// error of a stop that failed, if any.
  Future<Object?> stopAll() async {
    if (state.stopping) return null;
    final turns = {
      for (final r in [...state.live, ...state.queued]) r.turnId,
    };
    state = state.copyWith(stopping: true);
    Object? error;
    for (final id in turns) {
      try {
        await _service.cancelTurn(id);
      } catch (e) {
        error ??= e;
      }
    }
    if (!ref.mounted) return error;
    state = state.copyWith(stopping: false, activity: const []);
    await _reader.refresh();
    return error;
  }

  /// Stops the turn of one run.
  Future<void> stop(WorkRun run) async {
    await _service.cancelTurn(run.turnId);
    await _reader.refresh();
  }

  /// Runs an interrupted turn again.
  Future<void> resume(WorkRun run) async {
    await _service.resumeTurn(run.turnId);
    if (!ref.mounted) return;
    dismiss(run.runId);
    await _reader.refresh();
  }

  void dismiss(String runId) => state = state.copyWith(dismissed: {...state.dismissed, runId});

  Future<void> answer(AgentQuestion question, String answer) async {
    await _service.answerAgent(_place.space, question, answer);
    if (!ref.mounted) return;
    state = state.copyWith(questions: [...state.questions.where((q) => q.id != question.id)]);
    await _reader.refresh();
  }
}

final roomWorkProvider = NotifierProvider.autoDispose.family<RoomWorkNotifier, RoomWork, RoomPlace>(
  RoomWorkNotifier.new,
);

/// How many routines a room has. What it had last is kept, so that a chat
/// opened again starts right.
final roomRoutinesProvider = FutureProvider.family<int, RoomPlace>((ref, at) async {
  ref
    ..watch(accountIdProvider)
    ..follow(const {'routines'}, space: at.space, room: at.room);
  return (await ref.watch(tootiServiceProvider).fetchRoutines(at.space, roomId: at.room)).length;
});
