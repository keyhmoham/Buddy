import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app_dependencies.dart';
import '../assistant/assistant_common.dart';
import '../../core/utils/active_timer.dart';

/// The statuses the Today card filters its tasks by.
enum TodayFilter { needsYou, working, suggested, done }

/// What the Today card shows: the day's brief, the person's tasks and the
/// approvals waiting on them. Loaded once for the Explore page and shared by
/// the hero card and the strip that replaces it on scroll.
class TodayController extends ChangeNotifier {
  TodayController(this.dependencies, {this.refresh = const Duration(minutes: 1)});

  final AppDependencies dependencies;
  final Duration refresh;

  Map<String, dynamic> brief = const {};
  List<Map<String, dynamic>> tasks = const [];
  List<Map<String, dynamic>> approvals = const [];

  /// No proactive namespace on this node: nothing to show.
  bool available = false;
  bool loaded = false;
  bool _disposed = false;
  Timer? _timer;

  TodayFilter? _picked;

  /// Loads now and, unless [poll] is false, again every [refresh].
  void start({bool poll = true}) {
    unawaited(load());
    if (poll) _timer ??= ActiveTimer.periodic(refresh, (_) => unawaited(load()));
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _try(
    String ns,
    String action, [
    Map<String, dynamic> body = const {},
  ]) async {
    try {
      return jsonMap(
        await dependencies.service.invokeAction(ns, action, body: body),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    final results = await Future.wait([
      _try('proactive', 'tasks_list'),
      _try('proactive', 'brief_today'),
      _try('governance', 'approval_list', {'status': 'pending'}),
    ]);
    if (_disposed) return;
    loaded = true;
    available = results[0] != null;
    tasks = jsonList(results[0]?['tasks']);
    brief = jsonMap(results[1]?['brief']);
    approvals = jsonList(results[2]?['approvals']);
    notifyListeners();
  }

  static const _needsYouStatuses = {'needs_input', 'ready_for_review', 'failed'};

  List<Map<String, dynamic>> get needsYouTasks =>
      [for (final t in tasks) if (_needsYouStatuses.contains(t['status'])) t];
  List<Map<String, dynamic>> get workingTasks =>
      [for (final t in tasks) if (t['status'] == 'working') t];
  List<Map<String, dynamic>> get suggestedTasks =>
      [for (final t in tasks) if (t['status'] == 'suggested') t];
  List<Map<String, dynamic>> get doneTasks =>
      [for (final t in tasks) if (t['status'] == 'resolved') t];

  /// Approvals count as things that need the person, beside tasks.
  int get needsYou => needsYouTasks.length + approvals.length;
  int get working => workingTasks.length;
  int get suggested => suggestedTasks.length;
  int get done => doneTasks.length;
  int get active => needsYou + working + suggested;
  int get total => active + done;

  int count(TodayFilter f) => switch (f) {
        TodayFilter.needsYou => needsYou,
        TodayFilter.working => working,
        TodayFilter.suggested => suggested,
        TodayFilter.done => done,
      };

  /// The filter in effect: the person's pick, else the first with anything
  /// in it (what needs them comes first).
  TodayFilter get filter {
    final picked = _picked;
    if (picked != null) return picked;
    for (final f in TodayFilter.values) {
      if (count(f) > 0) return f;
    }
    return TodayFilter.needsYou;
  }

  void pick(TodayFilter f) {
    _picked = f;
    notifyListeners();
  }

  /// The brief's parts, for the highlights.
  Map<String, dynamic> get briefContent => jsonMap(brief['content']);
}
