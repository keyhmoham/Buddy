import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_dependencies.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shape.dart';
import '../../shared/widgets/overlay_panels.dart';
import '../assistant/assistant_common.dart';
import '../assistant/tasks_panel.dart';
import 'explore_text.dart';
import 'today_controller.dart';

/// The Explore page's lead card: today's brief and the person's tasks in
/// one place. A gradient hero (greeting, progress ring, three brief
/// highlights, status counters that filter the list) over one card of task
/// rows with inline actions.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.controller,
    required this.dependencies,
  });

  final TodayController controller;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.loaded || !controller.available) {
        return const SizedBox.shrink();
      }
      // One card, as in the mockup: the gradient hero with the task
      // sheet joined under it.
      return _HeroBlock(
        controller: controller,
        dependencies: dependencies,
        sheet: _TaskCard(controller: controller, dependencies: dependencies),
      );
    },
  );
}

/// The brand gradient behind the hero and the strip, derived from the
/// active theme so packs recolour it.
LinearGradient todayGradient(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  Color tone(Color c) {
    if (!dark) return c;
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness(math.min(hsl.lightness, .46))
        .withSaturation(math.min(hsl.saturation, .7))
        .toColor();
  }

  final a = tone(scheme.primary);
  final b = tone(scheme.tertiary);
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [a, Color.lerp(a, b, .55)!, b],
  );
}

/// Readable ink on the gradient.
Color todayInk(BuildContext context) {
  final colors = todayGradient(context).colors;
  final mid = colors[1];
  return ThemeData.estimateBrightnessForColor(mid) == Brightness.dark
      ? Colors.white
      : const Color(0xFF0B1726);
}

class _HeroBlock extends StatelessWidget {
  const _HeroBlock({
    required this.controller,
    required this.dependencies,
    required this.sheet,
  });

  final TodayController controller;
  final AppDependencies dependencies;
  final Widget sheet;

  static const _weekdaysEn = [
    'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN', //
  ];
  static const _monthsEn = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];
  static const _weekdaysFa = [
    'دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه', 'شنبه', 'یکشنبه', //
  ];
  static const _monthsFa = [
    'ژانویه', 'فوریه', 'مارس', 'آوریل', 'مه', 'ژوئن', //
    'ژوئیه', 'اوت', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر',
  ];

  @override
  Widget build(BuildContext context) {
    final ink = todayInk(context);
    final now = DateTime.now();
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    final handle = dependencies.sessionController.session?.handle ?? '';
    final (greetingEn, greetingFa, icon) = now.hour < 12
        ? ('GOOD MORNING', 'صبح بخیر', Icons.wb_sunny_outlined)
        : now.hour < 18
        ? ('GOOD AFTERNOON', 'عصر بخیر', Icons.wb_sunny_outlined)
        : ('GOOD EVENING', 'شب بخیر', Icons.nights_stay_outlined);
    final date = fa
        ? '${_weekdaysFa[now.weekday - 1]} ${now.day} ${_monthsFa[now.month - 1]}'
        : '${_weekdaysEn[now.weekday - 1]} ${now.day} ${_monthsEn[now.month - 1]}';
    final name = handle.isEmpty
        ? ''
        : (fa ? '، $handle' : ', ${handle.toUpperCase()}');
    final eyebrow = '${fa ? greetingFa : greetingEn}$name · $date';
    final highlights = _highlights(context, controller);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: todayGradient(context),
        borderRadius: AppShape.borderRadius(context, 26),
        boxShadow: [
          BoxShadow(
            color: todayGradient(context).colors[1].withValues(alpha: .35),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppShape.borderRadius(context, 26),
        child: Stack(
          children: [
            // Two soft discs, as in the mockup, for depth.
            PositionedDirectional(
              end: -70,
              top: -90,
              child: _Disc(size: 210, color: ink.withValues(alpha: .13)),
            ),
            PositionedDirectional(
              start: -60,
              bottom: 40,
              child: _Disc(size: 150, color: ink.withValues(alpha: .06)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: ink),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(icon, size: 13, color: ink),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          eyebrow,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: .3,
                                            color: ink.withValues(alpha: .85),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    exploreText(
                                      context,
                                      'Your day at a glance',
                                      'یک نگاه به روز شما',
                                    ),
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.4,
                                      color: ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            TodayRing(
                              done: controller.done,
                              total: controller.total,
                              size: 58,
                              ink: ink,
                              label: exploreText(context, 'done', 'انجام شد'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        for (final h in highlights) _Highlight(h: h, ink: ink),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final f in TodayFilter.values) ...[
                              if (f != TodayFilter.values.first)
                                const SizedBox(width: 6),
                              Expanded(
                                child: _Pill(
                                  count: controller.count(f),
                                  label: _filterLabel(context, f),
                                  selected: controller.filter == f,
                                  ink: ink,
                                  onTap: () => controller.pick(f),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                sheet,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _filterLabel(BuildContext context, TodayFilter f) => switch (f) {
  TodayFilter.needsYou => context.l10n.needsYou,
  TodayFilter.working => exploreText(context, 'Working', 'در حال انجام'),
  TodayFilter.suggested => exploreText(context, 'Suggested', 'پیشنهادی'),
  TodayFilter.done => exploreText(context, 'Done', 'انجام‌شده'),
};

class _Disc extends StatelessWidget {
  const _Disc({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    ),
  );
}

class _HighlightData {
  const _HighlightData(this.icon, this.bold, this.rest);
  final IconData icon;
  final String bold;
  final String rest;
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.h, required this.ink});
  final _HighlightData h;
  final Color ink;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: ink.withValues(alpha: .2),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(h.icon, size: 15, color: ink),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: h.bold,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (h.rest.isNotEmpty) TextSpan(text: ' ${h.rest}'),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.3,
              fontWeight: FontWeight.w500,
              color: ink,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Up to three highlights from the brief: the calendar, what needs the
/// person, and the day's tasks.
List<_HighlightData> _highlights(BuildContext context, TodayController c) {
  final content = c.briefContent;
  final calendar = jsonList(content['calendar']);
  final needs = jsonList(content['needs_you']);
  final tasks = jsonList(content['tasks']);
  String time(dynamic iso) {
    final t = DateTime.tryParse('$iso')?.toLocal();
    return t == null ? '' : '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  final out = <_HighlightData>[];
  if (calendar.isNotEmpty) {
    final now = DateTime.now();
    final next = calendar.firstWhere((e) {
      final start = DateTime.tryParse('${e['start']}')?.toLocal();
      return start != null && start.isAfter(now);
    }, orElse: () => const {});
    final n = calendar.length;
    final bold = exploreText(
      context,
      '$n ${n == 1 ? 'meeting' : 'meetings'}',
      '$n رویداد',
    );
    final nextText = next.isEmpty
        ? ''
        : exploreText(
            context,
            'today, next is ${next['summary']}${time(next['start']).isEmpty ? '' : ' at ${time(next['start'])}'}',
            'امروز، بعدی ${next['summary']}${time(next['start']).isEmpty ? '' : ' ساعت ${time(next['start'])}'}',
          );
    out.add(
      _HighlightData(
        Icons.event_rounded,
        bold,
        nextText.isEmpty ? exploreText(context, 'today', 'امروز') : nextText,
      ),
    );
  }
  if (needs.isNotEmpty) {
    final first = needs.first;
    final reason = [
      first['from'],
      first['reason'],
    ].where((x) => '${x ?? ''}'.isNotEmpty).join(' · ');
    out.add(
      _HighlightData(
        Icons.notifications_active_outlined,
        '${first['subject'] ?? ''}',
        needs.length > 1
            ? exploreText(
                context,
                '$reason (+${needs.length - 1} more)',
                '$reason (+${needs.length - 1} مورد دیگر)',
              )
            : reason,
      ),
    );
  }
  if (tasks.isNotEmpty) {
    final first = tasks.first;
    out.add(
      _HighlightData(
        Icons.auto_awesome_rounded,
        '${first['subject'] ?? ''}',
        [
          if ('${first['reason'] ?? ''}'.isNotEmpty) '${first['reason']}',
          if (tasks.length > 1)
            exploreText(
              context,
              '+${tasks.length - 1} more',
              '+${tasks.length - 1} مورد دیگر',
            ),
        ].join(' · '),
      ),
    );
  }
  if (out.isEmpty) {
    out.add(
      _HighlightData(
        Icons.check_circle_outline_rounded,
        context.l10n.aQuietDayNothingNeedsYou,
        '',
      ),
    );
  }
  return out.take(3).toList();
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.count,
    required this.label,
    required this.selected,
    required this.ink,
    required this.onTap,
  });

  final int count;
  final String label;
  final bool selected;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = todayGradient(context).colors[1];
    final fg = selected ? accent : ink;
    return Semantics(
      button: true,
      selected: selected,
      label: '$count $label',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? ink : ink.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? ink : ink.withValues(alpha: .22),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 16,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: fg.withValues(alpha: .92),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Progress ring: finished tasks of all of them, with the count inside.
class TodayRing extends StatelessWidget {
  const TodayRing({
    super.key,
    required this.done,
    required this.total,
    required this.size,
    required this.ink,
    this.label,
  });

  final int done;
  final int total;
  final double size;
  final Color ink;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final small = size < 48;
    return Semantics(
      label: '$done / $total',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            fraction: fraction,
            ink: ink,
            width: small ? 4 : 5,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$done/$total',
                  style: TextStyle(
                    fontSize: small ? 9.5 : 12,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                if (!small && label != null)
                  Text(
                    label!,
                    style: TextStyle(
                      fontSize: 8,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      color: ink.withValues(alpha: .8),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.ink,
    required this.width,
  });
  final double fraction;
  final Color ink;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(width / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = ink.withValues(alpha: .25);
    canvas.drawArc(arc, 0, math.pi * 2, false, track);
    if (fraction <= 0) return;
    final bar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = ink;
    canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * fraction, false, bar);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.ink != ink || old.width != width;
}

/// One row of the task card.
class _RowData {
  const _RowData({
    required this.tag,
    required this.color,
    required this.title,
    this.subtitle = '',
    this.action,
    this.onAction,
    this.filled = false,
    this.busy = false,
  });
  final String tag;
  final Color color;
  final String title;
  final String subtitle;
  final String? action;
  final VoidCallback? onAction;
  final bool filled;
  final bool busy;
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.controller, required this.dependencies});

  final TodayController controller;
  final AppDependencies dependencies;

  Future<void> _openTasks(BuildContext context) async {
    await showTasksPanel(context, dependencies);
    await controller.load();
  }

  Future<void> _openBrief(BuildContext context) => showFloatingPanel(
    context,
    SingleChildScrollView(
      child: BriefCard(
        brief: controller.brief,
        embedded: true,
        margin: const EdgeInsets.all(6),
      ),
    ),
    maxWidth: 560,
    barrierLabel: context.l10n.closeTasks,
  );

  Future<void> _task(
    BuildContext context,
    Map<String, dynamic> task,
    String action, [
    Map<String, dynamic> extra = const {},
  ]) async {
    final out = await runAction(context, dependencies, 'proactive', action, {
      'id': task['id'],
      ...extra,
    });
    if (out != null) await controller.load();
  }

  Future<void> _approve(BuildContext context, Map<String, dynamic> a) async {
    final out = await runAction(
      context,
      dependencies,
      'governance',
      'approval_answer',
      {'id': a['id'], 'answer': 'once'},
    );
    if (out != null) await controller.load();
  }

  Future<void> _answer(BuildContext context, Map<String, dynamic> task) async {
    final text = await askText(context, context.l10n.answer3, lines: 3);
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    await _task(context, task, 'task_answer', {'text': text.trim()});
  }

  String _detail(Map<String, dynamic> task) => [
    task['summary'],
    task['detail'],
    task['reason'],
    task['error'],
  ].map((x) => '${x ?? ''}').firstWhere((x) => x.isNotEmpty, orElse: () => '');

  List<_RowData> _rows(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warn = AppColors.warningOf(context);
    final f = controller.filter;
    switch (f) {
      case TodayFilter.needsYou:
        return [
          for (final a in controller.approvals)
            _RowData(
              tag: exploreText(context, 'APPROVAL', 'تأیید'),
              color: warn,
              title: '${a['summary'] ?? ''}',
              subtitle: [
                if ('${a['agent_name'] ?? ''}'.isNotEmpty) '${a['agent_name']}',
                if (jsonStrings(a['recipients']).isNotEmpty)
                  jsonStrings(a['recipients']).join(', '),
              ].join(' · '),
              action: exploreText(context, 'Approve', 'تأیید'),
              filled: true,
              onAction: () => _approve(context, a),
            ),
          for (final t in controller.needsYouTasks)
            switch ('${t['status']}') {
              'needs_input' => _RowData(
                tag: exploreText(context, 'NEEDS YOU', 'نیاز به شما'),
                color: warn,
                title: '${t['title'] ?? ''}',
                subtitle: _detail(t),
                action: context.l10n.answer3,
                filled: true,
                onAction: () => _answer(context, t),
              ),
              'failed' => _RowData(
                tag: exploreText(context, 'FAILED', 'ناموفق'),
                color: scheme.error,
                title: '${t['title'] ?? ''}',
                subtitle: _detail(t),
                action: t['retryable'] == true
                    ? context.l10n.tryAgain
                    : exploreText(context, 'Review', 'بررسی'),
                onAction: t['retryable'] == true
                    ? () => _task(context, t, 'task_start')
                    : () => _openTasks(context),
              ),
              _ => _RowData(
                tag: exploreText(context, 'DRAFT', 'پیش‌نویس'),
                color: scheme.primary,
                title: '${t['title'] ?? ''}',
                subtitle: _detail(t),
                action: exploreText(context, 'Review', 'بررسی'),
                onAction: () => _openTasks(context),
              ),
            },
        ];
      case TodayFilter.working:
        return [
          for (final t in controller.workingTasks)
            _RowData(
              tag: exploreText(context, 'WORKING', 'در حال انجام'),
              color: AppColors.successOf(context),
              title: '${t['title'] ?? ''}',
              subtitle: _detail(t),
              busy: true,
            ),
        ];
      case TodayFilter.suggested:
        return [
          for (final t in controller.suggestedTasks)
            _RowData(
              tag: exploreText(context, 'IDEA', 'پیشنهاد'),
              color: scheme.tertiary,
              title: '${t['title'] ?? ''}',
              subtitle: _detail(t),
              action: context.l10n.start,
              onAction: () => _task(context, t, 'task_start'),
            ),
        ];
      case TodayFilter.done:
        return [
          for (final t in controller.doneTasks)
            _RowData(
              tag: exploreText(context, 'DONE', 'انجام شد'),
              color: scheme.outline,
              title: '${t['title'] ?? ''}',
              subtitle: _detail(t),
              action: context.l10n.reopen,
              onAction: () => _task(context, t, 'task_reopen'),
            ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final noTasks = controller.total == 0;
    // Nothing to do: the task section goes away, leaving only the brief link.
    if (noTasks && controller.brief.isEmpty) return const SizedBox.shrink();
    final rows = _rows(context);
    final shown = rows.take(3).toList();
    final link = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: scheme.primary,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (shown.isEmpty && !noTasks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  controller.total == 0
                      ? context.l10n.allClear
                      : exploreText(
                          context,
                          'Nothing here right now.',
                          'فعلاً موردی نیست.',
                        ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
              _TaskRow(data: shown[i]),
            ],
            if (!noTasks) Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (!noTasks)
                    TextButton(
                      onPressed: () => _openTasks(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        exploreText(
                          context,
                          'All ${controller.total} tasks ›',
                          'همه ${controller.total} کار ›',
                        ),
                        style: link,
                      ),
                    ),
                  if (!noTasks) const Spacer(),
                  if (controller.brief.isNotEmpty)
                    TextButton(
                      onPressed: () => _openBrief(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        exploreText(context, 'Full brief ›', 'خلاصه کامل ›'),
                        style: link.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.data});
  final _RowData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: data.color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: data.color.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          data.tag,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: data.color,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          data.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (data.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        data.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (data.busy)
              const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              )
            else if (data.action != null)
              Center(
                child: data.filled
                    ? FilledButton(
                        onPressed: data.onAction,
                        style: _buttonStyle,
                        child: Text(data.action!),
                      )
                    : FilledButton.tonal(
                        onPressed: data.onAction,
                        style: _buttonStyle,
                        child: Text(data.action!),
                      ),
              ),
          ],
        ),
      ),
    );
  }

  static final _buttonStyle = FilledButton.styleFrom(
    minimumSize: const Size(0, 32),
    padding: const EdgeInsets.symmetric(horizontal: 13),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    shape: const StadiumBorder(),
  );
}

/// The brief on the resting page: a one-line strip that opens, in place,
/// into the full card (and folds back). Collapsed by default.
class TodayCollapsible extends StatefulWidget {
  const TodayCollapsible({
    super.key,
    required this.controller,
    required this.dependencies,
  });

  final TodayController controller;
  final AppDependencies dependencies;

  @override
  State<TodayCollapsible> createState() => _TodayCollapsibleState();
}

class _TodayCollapsibleState extends State<TodayCollapsible> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: !_open
        ? TodayStrip(
            controller: widget.controller,
            onOpen: () => setState(() => _open = true),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TodayHero(
                key: const ValueKey('home-assistant'),
                controller: widget.controller,
                dependencies: widget.dependencies,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: const ValueKey('today-collapse'),
                  onPressed: () => setState(() => _open = false),
                  icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
                  label: Text(exploreText(context, 'Collapse', 'بستن')),
                ),
              ),
            ],
          ),
  );
}

/// The one-line stand-in for the hero once it has scrolled away: the ring,
/// what needs the person, and a button back up to the full card.
class TodayStrip extends StatelessWidget {
  const TodayStrip({super.key, required this.controller, required this.onOpen});

  final TodayController controller;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.loaded || !controller.available) {
        return const SizedBox.shrink();
      }
      final ink = todayInk(context);
      final quiet = controller.needsYou == 0 && controller.working == 0;
      final line = quiet
          ? exploreText(
              context,
              'Nothing needs you right now',
              'فعلاً کاری منتظر شما نیست',
            )
          : exploreText(
              context,
              '${controller.needsYou} need you · ${controller.working} working',
              '${controller.needsYou} مورد نیاز به شما · ${controller.working} در حال انجام',
            );
      return Semantics(
        button: true,
        child: GestureDetector(
          onTap: onOpen,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: todayGradient(context),
              borderRadius: AppShape.borderRadius(context, 20),
              boxShadow: [
                BoxShadow(
                  color: todayGradient(context).colors[1].withValues(alpha: .3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  TodayRing(
                    done: controller.done,
                    total: controller.total,
                    size: 40,
                    ink: ink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        Text(
                          exploreText(
                            context,
                            'Your day at a glance · tap to expand',
                            'خلاصه آماده است · برای باز کردن بزنید',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: ink.withValues(alpha: .85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      exploreText(context, 'Open', 'باز کردن'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: todayGradient(context).colors[1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
