import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import 'assistant_common.dart';

part 'today.freezed.dart';

/// The parts the day's tasks are shown in, what needs the person first.
enum TodayFilter {
  needsYou({'needs_input', 'ready_for_review', 'failed'}),
  working({'working'}),
  suggested({'suggested'}),
  done({'resolved'});

  const TodayFilter(this.statuses);
  final Set<String> statuses;
}

/// The person's day: the brief, their tasks and what waits for them.
@freezed
abstract class Today with _$Today {
  const factory Today({
    @Default({}) Map<String, dynamic> brief,
    @Default([]) List<Map<String, dynamic>> tasks,

    /// False on a node without proactive work: nothing to show.
    @Default(false) bool available,
    @Default(false) bool loaded,

    /// The part the person opened.
    TodayFilter? picked,
  }) = _Today;

  const Today._();

  List<Map<String, dynamic>> tasksIn(TodayFilter f) => [
    for (final t in tasks)
      if (f.statuses.contains(t['status'])) t,
  ];

  int count(TodayFilter f) => tasksIn(f).length;

  int get done => count(TodayFilter.done);
  int get total => [for (final f in TodayFilter.values) count(f)].fold(0, (a, b) => a + b);

  /// The part on screen: the person's pick, else the first with anything in
  /// it.
  TodayFilter get filter =>
      picked ?? TodayFilter.values.firstWhere((f) => count(f) > 0, orElse: () => TodayFilter.needsYou);

  Map<String, dynamic> get briefContent => asJsonMap(brief['content']);
}

/// Keeps the day as the node has it while a page shows it.
class TodayNotifier extends Notifier<Today> {
  @override
  Today build() {
    ref.watch(accountIdProvider);
    final reader = LiveReader(
      ref.watch(liveProvider),
      const LiveInterest({'today'}),
      load,
      unheard: const Duration(minutes: 1),
    );
    ref.onDispose(reader.close);
    unawaited(Future.microtask(reader.refresh));
    return const Today();
  }

  void pick(TodayFilter f) => state = state.copyWith(picked: f);

  Future<void> load() async {
    final [tasks, brief] = await Future.wait([_ask('tasks_list'), _ask('brief_today')]);
    if (!ref.mounted) return;
    state = state.copyWith(
      loaded: true,
      available: tasks != null,
      tasks: jsonList(tasks?['tasks']),
      brief: asJsonMap(brief?['brief']),
    );
  }

  Future<Map<String, dynamic>?> _ask(String action) async {
    try {
      return asJsonMap(await ref.read(buddyServiceProvider).invokeAction('proactive', action));
    } catch (_) {
      return null;
    }
  }
}

final todayProvider = NotifierProvider.autoDispose<TodayNotifier, Today>(TodayNotifier.new);
