import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import 'routine_time_text.dart';

String statusOf(Map<String, dynamic> r) => r['status'] as String? ?? 'active';

/// A status in a word, for the filters and the rows.
String statusName(BuildContext context, String status) => switch (status) {
  'paused' => context.l10n.data('Paused'),
  'done' => context.l10n.data('Done'),
  'failed' => context.l10n.data('Failed'),
  _ => context.l10n.data('Active'),
};

enum _CardMenu { toggle, edit, delete }

/// A routine in the list: what it does, when, and how it went.
class RoutineRow extends StatelessWidget {
  const RoutineRow({
    super.key,
    required this.routine,
    required this.now,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });
  final Map<String, dynamic> routine;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String text(String key) => (routine[key] as String? ?? '').trim();
    int seconds(String key) => (routine[key] as num?)?.toInt() ?? 0;
    final periodic = routine['type'] == 'periodic';
    final status = statusOf(routine);
    final paused = status == 'paused', failed = status == 'failed';
    final finished = status == 'done' || failed;
    final next = parseT(routine['next_run_at']), last = parseT(routine['last_run_at']);
    final when = [
      if (status != 'active') statusName(context, status),
      periodic ? l10n.every(fmtDur(seconds('interval_sec'))) : l10n.onceAfter(fmtDur(seconds('delay_sec'))),
      if (next != null && !finished && !paused) l10n.next2(fmtRel(next, now)),
      if (last != null) l10n.last(fmtRel(last, now)),
      if (text('target').isNotEmpty) l10n.agent2(text('target')),
    ].join(' · ');
    // How it went tells more than what it was asked, once it has run.
    final about = text('last_result').isNotEmpty ? text('last_result') : text('task');
    return AppRow(
      title: text('name').isEmpty ? l10n.untitledRoutine : text('name'),
      leading: IconTile(periodic ? AppIcons.repeat : AppIcons.timer, warning: failed),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(when, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
          if (about.isNotEmpty)
            Text(
              about,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context).copyWith(color: failed ? context.palette.danger : null),
            ),
        ],
      ),
      end: AppPopupMenuButton<_CardMenu>(
        tooltip: l10n.routineActions,
        icon: Icon(AppIcons.more, color: context.palette.muted),
        onSelected: (choice) => switch (choice) {
          _CardMenu.toggle => onToggle(),
          _CardMenu.edit => onEdit(),
          _CardMenu.delete => onDelete(),
        },
        itemBuilder: (context) => [
          if (!finished)
            menuItem(_CardMenu.toggle, paused ? AppIcons.play : AppIcons.pause, paused ? l10n.resume : l10n.pause),
          menuItem(_CardMenu.edit, AppIcons.pencil, l10n.edit),
          menuItem(_CardMenu.delete, AppIcons.trash2, l10n.delete2, danger: true),
        ],
      ),
      onTap: onEdit,
    );
  }
}
