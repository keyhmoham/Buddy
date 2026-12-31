import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import 'assistant_common.dart';

part 'today.freezed.dart';

/// The parts the day's tasks are shown in, what needs the person first.
enum TodayFilter {
  needsYou('needs-you', {'needs_input', 'ready_for_review', 'failed'}),
  working('working', {'working'}),
  suggested('suggested', {'suggested'}),
  done('done', {'resolved'});

  const TodayFilter(this.address, this.statuses);

  /// What it is called in the address of the page.
  final String address;
  final Set<String> statuses;

  static TodayFilter? named(String address) => values.where((f) => f.address == address).firstOrNull;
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
  }) = _Today;

  const Today._();

  List<Map<String, dynamic>> tasksIn(TodayFilter f) => [
    for (final t in tasks)
      if (f.statuses.contains(t['status'])) t,
  ];

  int count(TodayFilter f) => tasksIn(f).length;

  int get done => count(TodayFilter.done);
  int get total => [for (final f in TodayFilter.values) count(f)].fold(0, (a, b) => a + b);

  /// The part to start with: the first with anything in it.
  TodayFilter get first => TodayFilter.values.firstWhere((f) => count(f) > 0, orElse: () => TodayFilter.needsYou);

  Map<String, dynamic> get briefContent => asJsonMap(brief['content']);
}

/// Keeps the day as the node has it while a page shows it.
class TodayNotifier extends Notifier<Today> {
  @override
  Today build() {
    ref.watch(accountIdProvider);
    ref.keepRead(load, const LiveInterest({'today'}), unheard: const Duration(minutes: 1));
    return const Today();
  }

  Future<void> load() async {
    final [tasks, brief] = await Future.wait([_ask('tasks_list'), _ask('brief_today')]);
    if (!ref.mounted) return;
    state = state.copyWith(
      loaded: true,
      // What was read before outlives a read that fails.
      available: state.available || tasks != null,
      tasks: tasks == null ? state.tasks : jsonList(tasks['tasks']),
      brief: brief == null ? state.brief : asJsonMap(brief['brief']),
    );
  }

  Future<Map<String, dynamic>?> _ask(String action) async {
    try {
      return asJsonMap(await ref.read(tootiServiceProvider).invokeAction('proactive', action));
    } catch (_) {
      return null;
    }
  }
}

final todayProvider = NotifierProvider.autoDispose<TodayNotifier, Today>(TodayNotifier.new);
