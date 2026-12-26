import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import 'routine_time_text.dart';
import '../../../design/widgets/app_menu.dart';

String statusOf(Map<String, dynamic> r) => r['status'] as String? ?? 'active';

/// Label, colour and icon for a routine status, shared by the filter tabs and
/// the status pill on each card.
(String, Color, IconData) statusStyle(
  BuildContext context,
  String status,
  ColorScheme scheme,
) =>
    switch (status) {
      'paused' => (
          context.l10n.data('Paused'),
          AppColors.warningOf(context),
          AppIcons.circlePause
        ),
      'done' => (
          context.l10n.data('Done'),
          AppColors.successOf(context),
          AppIcons.circleCheck
        ),
      'failed' => (
          context.l10n.data('Failed'),
          AppColors.dangerOf(context),
          AppIcons.circleAlert
        ),
      _ => (context.l10n.data('Active'), scheme.primary, AppIcons.zap),
    };

enum _CardMenu { toggle, edit, delete }

class RoutineCard extends StatelessWidget {
  const RoutineCard({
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
    final scheme = Theme.of(context).colorScheme;
    final periodic = (routine['type'] as String? ?? 'delayed') == 'periodic';
    final status = statusOf(routine);
    final (label, color, icon) = statusStyle(context, status, scheme);
    final paused = status == 'paused';
    final finished = status == 'done' || status == 'failed';
    final name = (routine['name'] as String? ?? '').trim();
    final task = (routine['task'] as String? ?? '').trim();
    final next = parseT(routine['next_run_at']);
    final last = parseT(routine['last_run_at']);
    final lastResult = (routine['last_result'] as String? ?? '').trim();
    final target = (routine['target'] as String? ?? '').trim();
    final interval = (routine['interval_sec'] as num?)?.toInt() ?? 0;
    final delay = (routine['delay_sec'] as num?)?.toInt() ?? 0;

    // Progress for active periodic routines between the anchor and next run.
    final anchor = (last ?? parseT(routine['created_at'])) ??
        now.subtract(Duration(seconds: interval > 0 ? interval : 3600));
    final progress =
        periodic && status == 'active' && next != null && next.isAfter(anchor)
            ? (now.difference(anchor).inMilliseconds /
                    math.max(1, next.difference(anchor).inMilliseconds))
                .clamp(0.0, 1.0)
            : null;

    final meta = TextStyle(fontSize: AppText.small, color: scheme.onSurfaceVariant);
    Widget metaItem(IconData i, String text, {bool emphasize = false}) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i,
              size: 15,
              color: emphasize ? scheme.primary : scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: emphasize
                    ? meta.copyWith(
                        color: scheme.primary, fontWeight: FontWeight.w700)
                    : meta),
          ),
        ]);

    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.innerOf(context)+ 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 6, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: ShapeDecoration(
                  color: ThemeRoles.wellFill(context),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppShape.controlOf(context)))),
              child: Icon(periodic ? AppIcons.repeat : AppIcons.timer,
                  size: 22, color: ThemeRoles.wellInk(context)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(name.isEmpty ? context.l10n.untitledRoutine : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: AppText.body, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      _StatusPill(label: label, color: color, icon: icon),
                    ]),
                    if (task.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(task,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppText.body,
                              height: 1.4,
                              color: scheme.onSurfaceVariant)),
                    ],
                    const SizedBox(height: 10),
                    Wrap(spacing: 14, runSpacing: 6, children: [
                      metaItem(
                          periodic ? AppIcons.repeat : AppIcons.timer,
                          periodic
                              ? context.l10n.every(fmtDur(interval))
                              : context.l10n.onceAfter(fmtDur(delay))),
                      metaItem(
                          target.isEmpty
                              ? AppIcons.zap
                              : AppIcons.bot,
                          target.isEmpty ? context.l10n.runsInline : context.l10n.agent2(target)),
                      if (next != null && !finished)
                        metaItem(
                            AppIcons.clock, context.l10n.next2(fmtRel(next, now)),
                            emphasize: !paused),
                      if (last != null)
                        metaItem(
                            AppIcons.history, context.l10n.last(fmtRel(last, now))),
                    ]),
                    if (progress != null) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: progress,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      const SizedBox(height: 4),
                      Text(context.l10n.untilNextRun((progress * 100).round()),
                          style: meta.copyWith(fontSize: AppText.small)),
                    ],
                    if (lastResult.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: status == 'failed'
                              ? AppColors.dangerOf(context).withValues(alpha: .12)
                              : context.surfaceColor(SurfaceRole.inset),
                          borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
                        ),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                  status == 'failed'
                                      ? AppIcons.circleAlert
                                      : AppIcons.receiptText,
                                  size: 16,
                                  color: status == 'failed'
                                      ? AppColors.dangerOf(context)
                                      : scheme.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(lastResult,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: meta.copyWith(height: 1.35))),
                            ]),
                      ),
                    ],
                  ]),
            ),
            AppPopupMenuButton<_CardMenu>(
              tooltip: context.l10n.routineActions,
              icon:
                  Icon(AppIcons.more, color: scheme.onSurfaceVariant),
              onSelected: (choice) {
                switch (choice) {
                  case _CardMenu.toggle:
                    onToggle();
                  case _CardMenu.edit:
                    onEdit();
                  case _CardMenu.delete:
                    onDelete();
                }
              },
              itemBuilder: (context) => [
                if (!finished)
                  PopupMenuItem(
                    value: _CardMenu.toggle,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(paused
                          ? AppIcons.play
                          : AppIcons.pause),
                      title: Text(paused ? context.l10n.resume : context.l10n.pause),
                    ),
                  ),
                PopupMenuItem(
                  value: _CardMenu.edit,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.pencil),
                    title: Text(context.l10n.edit),
                  ),
                ),
                PopupMenuItem(
                  value: _CardMenu.delete,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    iconColor: scheme.error,
                    textColor: scheme.error,
                    leading: const Icon(AppIcons.trash2),
                    title: Text(context.l10n.delete2),
                  ),
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

/// Rounded status pill (icon + label), the same as the requests panel's.
class _StatusPill extends StatelessWidget {
  const _StatusPill(
      {required this.label, required this.color, required this.icon});
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: AppText.small, fontWeight: FontWeight.w700, color: color)),
        ]),
      );
}
