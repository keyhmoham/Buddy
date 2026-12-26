import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/docked_panel.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/app_dependencies.dart';
import 'assistant_common.dart';
import 'today_controller.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';

/// Opens the day and its tasks: a page on phones, a panel at the side on
/// wider screens.
Future<void> showTasksPanel(
  BuildContext context,
  AppDependencies dependencies,
) => showPageOrDock(
  context,
  (_) => TasksPanel(dependencies: dependencies),
  barrierLabel: context.l10n.closeTasks,
);

/// The person's day: what is planned, what their agents need from them, and
/// what those suggest, work on or finished. Start hands a suggestion to the
/// lead; a task that needs input takes an answer; a finished one is resolved
/// or reopened.
class TasksPanel extends StatefulWidget {
  const TasksPanel({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<TasksPanel> createState() => _TasksPanelState();
}

class _TasksPanelState extends State<TasksPanel> {
  late final _day = TodayController(widget.dependencies)..start();
  bool _looking = false;

  @override
  void dispose() {
    _day.dispose();
    super.dispose();
  }

  /// Has the agents look for something to suggest.
  Future<void> _look() async {
    setState(() => _looking = true);
    await runAction(
      context,
      widget.dependencies,
      'proactive',
      'research_now',
      const {},
      inlineText(
        context,
        'Looking. What is found comes to your assistant’s chat.',
        'در حال بررسی. هرچه پیدا شود در گفتگوی دستیار می‌آید.',
      ),
    );
    if (mounted) setState(() => _looking = false);
  }

  String _name(TodayFilter f) => switch (f) {
    TodayFilter.needsYou => inlineText(context, 'Needs you', 'منتظر شما'),
    TodayFilter.working => inlineText(context, 'Working', 'در حال انجام'),
    TodayFilter.suggested => inlineText(context, 'Suggested', 'پیشنهاد'),
    TodayFilter.done => inlineText(context, 'Done', 'انجام شده'),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _day,
    builder: (context, _) => Scaffold(
      appBar: PageAppBar(
        title: Text(context.l10n.today),
        actions: [
          RoundAction(
            icon: AppIcons.plus,
            tooltip: context.l10n.lookNow,
            primary: true,
            onPressed: _looking ? null : _look,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: SegmentedTabBar(
              labels: [for (final f in TodayFilter.values) _name(f)],
              selectedIndex: _day.filter.index,
              onTap: (i) => _day.pick(TodayFilter.values[i]),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _day.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  context.metrics.gutter,
                  0,
                  context.metrics.gutter,
                  context.space(24) + MediaQuery.viewPaddingOf(context).bottom,
                ),
                children: _parts(),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _parts() {
    if (!_day.loaded) {
      return [
        SizedBox(height: context.space(12)),
        const SkeletonListTile(),
        const SkeletonListTile(),
        const SkeletonListTile(),
      ];
    }
    if (!_day.available) {
      return [
        NothingHere(
          icon: AppIcons.warning,
          title: inlineText(
            context,
            'Your day did not load',
            'برنامه‌ی روز بارگیری نشد',
          ),
          below: Center(
            child: RowButton(
              label: context.l10n.tryAgain,
              onPressed: () => unawaited(_day.load()),
            ),
          ),
        ),
      ];
    }
    final filter = _day.filter;
    final plan = filter == TodayFilter.needsYou ? _plan() : const <Widget>[];
    final parts = [
      if (plan.isNotEmpty) ...[
        SectionTitle(
          inlineText(context, 'Today’s plan', 'برنامه‌ی روز'),
        ),
        ListCard(children: plan),
      ],
      ..._tasks(filter),
      // What waits for a yes stands with what waits for an answer.
      if (filter == TodayFilter.needsYou) ..._tasks(TodayFilter.suggested),
    ];
    if (parts.isNotEmpty) return parts;
    return [
      NothingHere(
        icon: filter == TodayFilter.done ? AppIcons.check : AppIcons.spark,
        title: context.l10n.nothingInThisView,
        text: context.l10n.yourAgentsSuggestTasksHereAs,
      ),
    ];
  }

  List<Widget> _tasks(TodayFilter f) {
    final tasks = switch (f) {
      TodayFilter.needsYou => _day.needsYouTasks,
      TodayFilter.working => _day.workingTasks,
      TodayFilter.suggested => _day.suggestedTasks,
      TodayFilter.done => _day.doneTasks,
    };
    if (tasks.isEmpty) return const [];
    return [
      SectionTitle(_name(f)),
      ListCard(
        children: [
          for (final t in tasks)
            TaskRow(
              key: ValueKey('task-${t['id']}'),
              task: t,
              dependencies: widget.dependencies,
              reload: _day.load,
            ),
        ],
      ),
    ];
  }

  /// The morning brief: the day's events, then what it says needs the person,
  /// then the tasks it names.
  List<Widget> _plan() {
    final content = _day.briefContent;
    Widget line(IconData icon, Object? title, String text) => AppRow(
      leading: IconTile(icon),
      title: '$title',
      titleDirection: scriptDirectionOf('$title'),
      subtitle: text.isEmpty
          ? null
          : Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context),
            ),
    );
    return [
      for (final e in jsonList(content['calendar']))
        line(AppIcons.calendar, e['summary'], _when(e)),
      for (final n in jsonList(content['needs_you']))
        line(
          AppIcons.info,
          n['subject'],
          [
            n['from'],
            n['reason'],
          ].map((x) => '${x ?? ''}').where((x) => x.isNotEmpty).join(' · '),
        ),
      for (final t in jsonList(content['tasks']))
        line(AppIcons.check, t['subject'], '${t['reason'] ?? ''}'),
    ];
  }

  String _when(Map<String, dynamic> event) {
    if (event['all_day'] == true) return context.l10n.allDay;
    final at = DateTime.tryParse('${event['start']}');
    if (at == null) return '';
    final time = clockOf(context, at);
    return inlineText(context, 'At $time', 'ساعت $time');
  }
}

/// One task of an agent, with the next thing to do about it as its button. A
/// tap shows all of it.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.dependencies,
    required this.reload,
  });
  final Map<String, dynamic> task;
  final AppDependencies dependencies;
  final Future<void> Function() reload;

  String get _status => '${task['status']}';

  String get _detail => [
    task['summary'],
    task['detail'],
    task['reason'],
    task['error'],
  ].map((x) => '${x ?? ''}').firstWhere((x) => x.isNotEmpty, orElse: () => '');

  Future<void> _do(
    BuildContext context,
    String action, [
    Map<String, dynamic> extra = const {},
  ]) async {
    final out = await runAction(context, dependencies, 'proactive', action, {
      'id': task['id'],
      ...extra,
    });
    if (out != null) await reload();
  }

  Future<void> _answer(BuildContext context) async {
    final text = await askText(context, context.l10n.answer3, lines: 3);
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    await _do(context, 'task_answer', {'text': text.trim()});
  }

  /// What can be done about it, the likeliest first.
  List<(String, Future<void> Function(BuildContext))> _acts(
    BuildContext context,
  ) {
    final l = context.l10n;
    (String, Future<void> Function(BuildContext)) act(
      String label,
      String action,
    ) => (label, (c) => _do(c, action));
    return [
      ...switch (_status) {
        'suggested' => [
          act(l.start, 'task_start'),
          act(l.hideLabel, 'task_hide'),
        ],
        'needs_input' => [
          (l.answer3, _answer),
          act(l.resolve, 'task_resolve'),
        ],
        'failed' => [
          if (task['retryable'] == true) act(l.tryAgain, 'task_start'),
          act(l.resolve, 'task_resolve'),
        ],
        'ready_for_review' => [act(l.resolve, 'task_resolve')],
        'resolved' => [act(l.reopen, 'task_reopen')],
        _ => const [],
      },
    ];
  }

  String _state(BuildContext context) => switch (_status) {
    'needs_input' => inlineText(
      context,
      'Waits for your answer',
      'منتظر پاسخ شما',
    ),
    'ready_for_review' => inlineText(
      context,
      'Ready for you to look at',
      'آماده‌ی بازبینی شما',
    ),
    'failed' => inlineText(context, 'It did not work out', 'انجام نشد'),
    'working' => inlineText(context, 'In progress', 'در حال انجام'),
    'suggested' => inlineText(context, 'Suggested', 'پیشنهاد'),
    'resolved' => inlineText(context, 'Done', 'انجام شده'),
    _ => inlineText(context, 'Task', 'کار'),
  };

  void _showAll(BuildContext context) {
    final detail = _detail;
    unawaited(
      showAppSheet<void>(
        context,
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.metrics.gutter,
            0,
            context.metrics.gutter,
            context.space(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetTitle('${task['title']}', text: _state(context)),
              if (detail.isNotEmpty)
                Padding(
                  padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 16)),
                  child: AutoDirection(text: detail, child: Text(detail)),
                ),
              for (final (i, (label, act)) in _acts(context).indexed)
                Padding(
                  padding: context.insets(const EdgeInsets.only(top: 8)),
                  child: WideButton(
                    label: label,
                    quiet: i > 0,
                    onPressed: () {
                      Navigator.of(context, rootNavigator: true).pop();
                      unawaited(act(context));
                    },
                  ),
                ),
            ],
          ),
        ),
        fullScreen: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final acts = _acts(context);
    final detail = _detail;
    final title = '${task['title']}';
    return AppRow(
      leading: IconTile(
        switch (_status) {
          'needs_input' || 'failed' => AppIcons.warning,
          'working' => AppIcons.clock,
          'suggested' => AppIcons.spark,
          _ => AppIcons.check,
        },
        warning: _status == 'needs_input' || _status == 'failed',
      ),
      title: title,
      titleDirection: scriptDirectionOf(title),
      subtitle: Text(
        detail.isEmpty ? _state(context) : detail.replaceAll('\n', ' '),
        textDirection: detail.isEmpty ? null : scriptDirectionOf(detail),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppRow.subtitleStyle(context).copyWith(
          color: _status == 'failed' ? context.palette.danger : null,
        ),
      ),
      end: acts.isEmpty
          ? null
          : RowButton(
              label: acts.first.$1,
              onPressed: () => unawaited(acts.first.$2(context)),
            ),
      onTap: () => _showAll(context),
    );
  }
}

/// The latest suggestion, shown above the home chat's composer until it is
/// started or hidden.
class SuggestionBanner extends StatefulWidget {
  const SuggestionBanner({
    super.key,
    required this.dependencies,
    this.onOpenTasks,
  });
  final AppDependencies dependencies;
  final VoidCallback? onOpenTasks;

  @override
  State<SuggestionBanner> createState() => _SuggestionBannerState();
}

class _SuggestionBannerState extends State<SuggestionBanner> {
  Map<String, dynamic> task = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final out = asJsonMap(
        await widget.dependencies.service.invokeAction(
          'proactive',
          'suggestion_latest',
        ),
      );
      if (mounted) setState(() => task = asJsonMap(out['task']));
    } catch (_) {
      // No proactive namespace on this node: no banner.
    }
  }

  Future<void> _do(String action) async {
    final out = await runAction(
      context,
      widget.dependencies,
      'proactive',
      action,
      {'id': task['id']},
    );
    if (out != null && mounted) setState(() => task = const {});
  }

  @override
  Widget build(BuildContext context) {
    if (task.isEmpty) return const SizedBox.shrink();
    return Material(
      color: ThemeRoles.selectedFill(context),
      shape: context.style.shapeOf(context.corners(16)),
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6)),
        child: Row(
          children: [
            Icon(
              AppIcons.lightbulb,
              size: context.iconSize(18),
              color: ThemeRoles.selectedInk(context),
            ),
            SizedBox(width: context.space(8)),
            Expanded(
              child: InkWell(
                onTap:
                    widget.onOpenTasks ??
                    () => showTasksPanel(context, widget.dependencies),
                child: Text(
                  '${task['title']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: ThemeRoles.selectedInk(context)),
                ),
              ),
            ),
            TextButton(
              onPressed: () => _do('task_start'),
              child: Text(context.l10n.start),
            ),
            IconButton(
              tooltip: context.l10n.hideLabel,
              onPressed: () => _do('task_hide'),
              icon: Icon(AppIcons.close, size: context.iconSize(18)),
            ),
          ],
        ),
      ),
    );
  }
}
