import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';

Widget healthPage(AdminPageHostState host) {
  final report = asJsonMap(host.widget.results['admin.health']);
  final checks = asJsonMaps(report['checks']);
  final pluginHealth = asJsonMaps(
    asJsonMap(host.widget.results['admin.plugins_health'])['health'],
  );
  final counts = asJsonMap(report['counts']);
  String statusOf(Map<String, dynamic> c) =>
      '${c['status'] ?? (c['ok'] == true ? 'ok' : 'fail')}';
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final check in checks) {
    (groups['${check['group'] ?? 'Platform'}'] ??= []).add(check);
  }
  if (pluginHealth.isNotEmpty) groups['Module health'] = pluginHealth;
  for (final rows in groups.values) {
    rows.sort(
      (a, b) => healthRank(statusOf(a)).compareTo(healthRank(statusOf(b))),
    );
  }
  final fail = counts.isNotEmpty
      ? integer(counts['fail'])
      : checks.where((c) => '${c['status']}' == 'fail').length;
  final warn = counts.isNotEmpty
      ? integer(counts['warn'])
      : checks.where((c) => '${c['status']}' == 'warn').length;
  final ok = counts.isNotEmpty
      ? integer(counts['ok'])
      : checks.where((c) => '${c['status']}' == 'ok').length;
  final total = ok + warn + fail;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminHeroCard(
        tone: fail > 0
            ? AppColors.dangerOf(host.context)
            : warn > 0
            ? AppColors.warningOf(host.context)
            : AppColors.successOf(host.context),
        icon: fail > 0
            ? AppIcons.shieldAlert
            : warn > 0
            ? AppIcons.lightbulb
            : AppIcons.badgeCheck,
        title: fail > 0
            ? '$fail ${fail == 1 ? 'check needs' : 'checks need'} fixing'
            : warn > 0
            ? host.context.l10n.workingWithToReview(warn)
            : host.context.l10n.healthyDeployment,
        message: total == 0
            ? host.context.l10n.reCheckTheDeploymentToLoad
            : host.context.l10n.checkedSecretsAreNeverShownOnly(
                adminDate(report['generated_at']),
              ),
        actions: [
          FilledButton.tonalIcon(
            onPressed: host.widget.onRefresh,
            icon: Icon(AppIcons.refreshCw, size: host.context.iconSize(18)),
            label: const AdminText('Re-check'),
          ),
        ],
        visual: AdminDonutChart(
          size: 140,
          center: total == 0 ? '—' : '${(ok / total * 100).round()}%',
          caption: 'healthy',
          slices: [
            AdminChartSlice(
              host.context.l10n.healthy,
              ok.toDouble(),
              AppColors.successOf(host.context),
            ),
            AdminChartSlice(
              host.context.l10n.worthALook,
              warn.toDouble(),
              AppColors.warningOf(host.context),
            ),
            AdminChartSlice(
              host.context.l10n.needFixing,
              fail.toDouble(),
              AppColors.dangerOf(host.context),
            ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(16)),
      AdminGrid(
        maxColumns: 3,
        minTileWidth: 180,
        children: [
          AdminStatCard(
            label: host.context.l10n.needFixing,
            value: '$fail',
            hint: fail > 0
                ? host.context.l10n.brokenOrUnsafe
                : host.context.l10n.nothingBroken,
            icon: AppIcons.circleX,
            tone: fail > 0
                ? AppColors.dangerOf(host.context)
                : AppColors.successOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.worthALook,
            value: '$warn',
            hint: host.context.l10n.worksButSomethingIsUnset,
            icon: AppIcons.circleAlert,
            tone: warn > 0 ? AppColors.warningOf(host.context) : null,
          ),
          AdminStatCard(
            label: host.context.l10n.healthy,
            value: '$ok',
            icon: AppIcons.circleCheck,
            tone: AppColors.successOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      for (final group in groups.entries) ...[
        AdminSectionCard(
          title: group.key,
          trailing: AdminText(
            '${group.value.where((c) => adminTone(statusOf(c)) == AdminTone.ok).length}/${group.value.length} ok',
            style: host.muted(),
          ),
          padding: host.context.insets(
            const EdgeInsets.fromLTRB(12, 0, 12, 10),
          ),
          child: Column(
            children: [
              for (final c in group.value)
                Builder(
                  builder: (context) {
                    final tone = adminTone(statusOf(c));
                    final color = adminToneColor(context, tone);
                    final detail = '${c['detail'] ?? c['message'] ?? ''}';
                    final fix = '${c['fix'] ?? ''}';
                    return Container(
                      margin: context.insets(const EdgeInsets.only(top: 6)),
                      padding: context.insets(const EdgeInsets.all(12)),
                      decoration: ShapeDecoration(
                        color: tone == AdminTone.ok
                            ? Colors.transparent
                            : color.withValues(alpha: .08),
                        shape: context.style.shape(AppShape.controlOf(context)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            adminToneIcon(tone),
                            color: color,
                            size: context.iconSize(22),
                          ),
                          SizedBox(width: context.space(12)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AdminText(
                                  '${c['label'] ?? c['name'] ?? c['id']}',
                                  style: TextStyle(
                                    fontWeight: context.weight(700),
                                  ),
                                ),
                                if (detail.isNotEmpty) ...[
                                  SizedBox(height: context.space(3)),
                                  AdminText(detail, style: host.muted()),
                                ],
                                if (fix.isNotEmpty && tone != AdminTone.ok) ...[
                                  SizedBox(height: context.space(8)),
                                  Container(
                                    padding: context.insets(
                                      const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    decoration: ShapeDecoration(
                                      color: ThemeRoles.selectedFill(context),
                                      shape: context.style.shapeOf(
                                        context.corners(12),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          AppIcons.wrench,
                                          size: context.iconSize(16),
                                          color: ThemeRoles.selectedInk(
                                            context,
                                          ),
                                        ),
                                        SizedBox(width: context.space(6)),
                                        Flexible(
                                          child: AdminText(
                                            'Fix: $fix',
                                            style: TextStyle(
                                              fontSize: context.text.small,
                                              color: ThemeRoles.selectedInk(
                                                context,
                                              ),
                                              fontWeight: context.weight(600),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        SizedBox(height: host.context.space(14)),
      ],
      if (checks.isEmpty && pluginHealth.isEmpty)
        AdminEmptyState(
          host.context.l10n.noHealthReport,
          host.context.l10n.reCheckTheDeploymentToLoad,
          icon: AppIcons.activity,
        ),
    ],
  );
}
