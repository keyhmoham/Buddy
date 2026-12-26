import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/page_parts.dart';
import 'admin_cards.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../core/utils/capitalized.dart';

Widget chatReportsPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final response = asJsonMap(host.widget.results['users.admin_chat_reports']);
  final reports = asJsonMaps(response['reports']);
  final open = integer(response['open']);
  const statuses = ['open', 'resolved', 'dismissed', 'all'];
  final status = host.reportStatus;
  String person(dynamic ref) {
    final m = asJsonMap(ref);
    final name = '${m['display_name'] ?? ''}'.trim();
    final handle = '${m['handle'] ?? ''}'.trim();
    if (name.isNotEmpty && handle.isNotEmpty) return '$name (@$handle)';
    return name.isNotEmpty
        ? name
        : handle.isNotEmpty
        ? '@$handle'
        : host.context.l10n.unknown;
  }

  Future<void> resolve(Map<String, dynamic> r, String to) async {
    try {
      await host.widget.onDirectAction('users', 'admin_chat_report_resolve', {
        'id': r['id'],
        'status': to,
      });
    } catch (_) {
      // The console reports the error.
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 2,
        children: [
          AdminStatCard(
            label: host.context.l10n.openReports,
            value: '$open',
            hint: open == 0
                ? host.context.l10n.nothingWaitsForADecision
                : host.context.l10n.readTheCopiedMessagesThenResolve,
            icon: AppIcons.flag,
            tone: open == 0
                ? AppColors.successOf(host.context)
                : AppColors.warningOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.shown,
            value: '${reports.length}',
            hint: status == 'all'
                ? host.context.l10n.everyReport
                : host.context.l10n.reports(status),
            icon: AppIcons.inbox,
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      Wrap(
        spacing: host.context.space(8),
        runSpacing: host.context.space(8),
        children: [
          for (final s in statuses)
            ChoiceChip(
              label: AdminText(capitalized(s)),
              selected: s == status,
              onSelected: (_) {
                host.update(() => host.reportStatus = s);
                host.widget.onQuery?.call('users.admin_chat_reports', {
                  'status': s,
                });
              },
            ),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      AdminSectionCard(
        title: host.context.l10n.reports2,
        icon: AppIcons.flag,
        subtitle: host.context.l10n.eachReportCarriesACopyOf,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: reports.isEmpty
            ? AdminEmptyState(
                host.context.l10n.noReports,
                host.context.l10n.whatPeopleReportInTheirChats,
                icon: AppIcons.flag,
              )
            : Column(
                children: [
                  for (final r in reports)
                    ExpansionTile(
                      shape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      collapsedShape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      leading: AppAvatar(
                        person(r['reported']),
                        icon: AppIcons.flag,
                        size: 40,
                        avatar: avatarOf(r['reported']),
                      ),
                      title: AdminText(
                        '${humanKey('${r['reason'] ?? 'other'}')} · ${r['kind'] == 'message' ? 'a message' : 'a chat'}',
                        style: TextStyle(fontWeight: host.context.weight(700)),
                      ),
                      subtitle: AdminText(
                        host.context.l10n.aboutBy(
                          person(r['reported']),
                          person(r['reporter']),
                          adminDate(r['created_at']),
                        ),
                      ),
                      trailing: AdminStatusPill('${r['status'] ?? 'open'}'),
                      childrenPadding: host.context.insets(
                        const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      ),
                      children: [
                        AdminKeyValue(
                          host.context.l10n.where,
                          r['direct'] == true || r['room_id'] == null
                              ? 'Direct chat'
                              : '${r['space_name'] ?? 'Room'}',
                        ),
                        if ('${r['note'] ?? ''}'.isNotEmpty)
                          AdminKeyValue(host.context.l10n.note, '${r['note']}'),
                        if (r['resolved_by'] != null)
                          AdminKeyValue(
                            host.context.l10n.decidedBy,
                            '${r['resolved_by'] is Map ? person(r['resolved_by']) : 'An admin'} · ${adminDate(r['resolved_at'])}',
                          ),
                        SizedBox(height: host.context.space(8)),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: AdminText(
                            'Messages',
                            style: SectionTitle.styleOf(host.context),
                          ),
                        ),
                        SizedBox(height: host.context.space(6)),
                        for (final m in asJsonMaps(r['evidence']))
                          Container(
                            width: double.infinity,
                            margin: host.context.insets(
                              const EdgeInsets.only(bottom: 6),
                            ),
                            padding: host.context.insets(
                              const EdgeInsets.all(10),
                            ),
                            decoration: ShapeDecoration(
                              color: '${m['id']}' == '${r['message_id']}'
                                  ? scheme.errorContainer
                                  : host.context.surfaceColor(
                                      SurfaceRole.inset,
                                    ),
                              shape: host.context.style.shape(
                                AppShape.innerOf(host.context),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AdminText(
                                  '${person(m['sender'])} · ${adminDate(m['created_at'])}${m['edited_at'] != null ? ' · edited' : ''}',
                                  style: TextStyle(
                                    fontSize: host.context.text.small,
                                    fontWeight: host.context.weight(700),
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                SizedBox(height: host.context.space(2)),
                                KeyedSubtree(
                                  key: PageStorageKey<String>(
                                    'evidence:${r['id']}:${m['id']}',
                                  ),
                                  child: SelectableText(
                                    '${m['body'] ?? ''}'.isEmpty
                                        ? host.context.l10n.attachmentS(
                                            "${m['attachments'] ?? 0}",
                                          )
                                        : '${m['body']}',
                                    style: TextStyle(
                                      fontSize: host.context.text.label,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(height: host.context.space(8)),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: host.context.space(8),
                          runSpacing: host.context.space(8),
                          children: [
                            if ('${r['status']}' == 'open') ...[
                              OutlinedButton.icon(
                                onPressed: () => resolve(r, 'dismissed'),
                                icon: Icon(
                                  AppIcons.circleMinus,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(host.context.l10n.dismiss),
                              ),
                              FilledButton.icon(
                                onPressed: () => resolve(r, 'resolved'),
                                icon: Icon(
                                  AppIcons.check,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(
                                  host.context.l10n.markResolved,
                                ),
                              ),
                            ] else
                              OutlinedButton.icon(
                                onPressed: () => resolve(r, 'open'),
                                icon: Icon(
                                  AppIcons.undo2,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(host.context.l10n.reopen),
                              ),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
      ),
    ],
  );
}

Widget postReportsPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final response = asJsonMap(host.widget.results['posts.admin_post_reports']);
  final reports = asJsonMaps(response['reports']);
  final open = integer(response['open']);
  const statuses = ['open', 'resolved', 'dismissed', 'all'];
  final status = host.postReportStatus;
  String person(dynamic ref) {
    final m = asJsonMap(ref);
    final name = '${m['display_name'] ?? ''}'.trim();
    final handle = '${m['handle'] ?? ''}'.trim();
    if (name.isNotEmpty && handle.isNotEmpty && name != handle) {
      return '$name (@$handle)';
    }
    return handle.isNotEmpty
        ? '@$handle'
        : name.isNotEmpty
        ? name
        : host.context.l10n.unknown;
  }

  Future<void> resolve(
    Map<String, dynamic> r,
    String to, {
    bool remove = false,
  }) async {
    try {
      await host.widget.onDirectAction('posts', 'admin_post_report_resolve', {
        'id': r['id'],
        'status': to,
        if (remove) 'remove_post': true,
      });
    } catch (_) {
      // The console reports the error.
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 2,
        children: [
          AdminStatCard(
            label: host.context.l10n.openReports,
            value: '$open',
            hint: open == 0
                ? host.context.l10n.nothingWaitsForADecision
                : host.context.l10n.readTheReportedPostThenRemove,
            icon: AppIcons.circleAlert,
            tone: open == 0
                ? AppColors.successOf(host.context)
                : AppColors.warningOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.shown,
            value: '${reports.length}',
            hint: status == 'all'
                ? host.context.l10n.everyReport
                : host.context.l10n.reports(status),
            icon: AppIcons.inbox,
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      Wrap(
        spacing: host.context.space(8),
        runSpacing: host.context.space(8),
        children: [
          for (final s in statuses)
            ChoiceChip(
              label: AdminText(capitalized(s)),
              selected: s == status,
              onSelected: (_) {
                host.update(() => host.postReportStatus = s);
                host.widget.onQuery?.call('posts.admin_post_reports', {
                  'status': s,
                });
              },
            ),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      AdminSectionCard(
        title: host.context.l10n.reports2,
        icon: AppIcons.circleAlert,
        subtitle: host.context.l10n.eachReportCarriesACopyOf2,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: reports.isEmpty
            ? AdminEmptyState(
                host.context.l10n.noReports,
                host.context.l10n.postsPeopleReportInTheFeed,
                icon: AppIcons.circleAlert,
              )
            : Column(
                children: [
                  for (final r in reports)
                    ExpansionTile(
                      shape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      collapsedShape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      leading: AppAvatar(
                        person(r['accused']),
                        icon: AppIcons.circleAlert,
                        size: 40,
                        avatar: avatarOf(r['accused']),
                      ),
                      title: AdminText(
                        r['deleted'] == true
                            ? host.context.l10n.reasonOnAPostRemoved(
                                humanKey('${r['reason'] ?? 'other'}'),
                              )
                            : host.context.l10n.reasonOnAPost(
                                humanKey('${r['reason'] ?? 'other'}'),
                              ),
                        style: TextStyle(fontWeight: host.context.weight(700)),
                      ),
                      subtitle: AdminText(
                        host.context.l10n.byReportedBy(
                          person(r['accused']),
                          person(r['reporter']),
                          adminDate(r['created_at']),
                        ),
                      ),
                      trailing: AdminStatusPill('${r['status'] ?? 'open'}'),
                      childrenPadding: host.context.insets(
                        const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      ),
                      children: [
                        if ('${r['note'] ?? ''}'.isNotEmpty)
                          AdminKeyValue(host.context.l10n.note, '${r['note']}'),
                        if (r['resolved_by'] != null)
                          AdminKeyValue(
                            host.context.l10n.decidedBy,
                            '${person(r['resolved_by'])} · ${adminDate(r['resolved_at'])}',
                          ),
                        SizedBox(height: host.context.space(8)),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: AdminText(
                            host.context.l10n.reportedPost,
                            style: SectionTitle.styleOf(host.context),
                          ),
                        ),
                        SizedBox(height: host.context.space(6)),
                        Container(
                          width: double.infinity,
                          padding: host.context.insets(
                            const EdgeInsets.all(10),
                          ),
                          decoration: ShapeDecoration(
                            color: scheme.errorContainer,
                            shape: host.context.style.shape(
                              AppShape.innerOf(host.context),
                            ),
                          ),
                          child: KeyedSubtree(
                            key: PageStorageKey<String>(
                              'post-report:${r['id']}',
                            ),
                            child: SelectableText(
                              '${r['body'] ?? ''}',
                              style: TextStyle(
                                fontSize: host.context.text.label,
                              ),
                            ),
                          ),
                        ),
                        if (r['current_body'] != null &&
                            '${r['current_body']}' != '${r['body']}') ...[
                          SizedBox(height: host.context.space(6)),
                          AdminKeyValue(
                            host.context.l10n.editedSince,
                            '${r['current_body']}',
                          ),
                        ],
                        SizedBox(height: host.context.space(8)),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: host.context.space(8),
                          runSpacing: host.context.space(8),
                          children: [
                            if ('${r['status']}' == 'open') ...[
                              OutlinedButton.icon(
                                onPressed: () => resolve(r, 'dismissed'),
                                icon: Icon(
                                  AppIcons.circleMinus,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(host.context.l10n.dismiss),
                              ),
                              if (r['deleted'] != true)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      resolve(r, 'resolved', remove: true),
                                  icon: Icon(
                                    AppIcons.trash2,
                                    size: host.context.iconSize(18),
                                  ),
                                  label: AdminText(
                                    host.context.l10n.removePost,
                                  ),
                                ),
                              FilledButton.icon(
                                onPressed: () => resolve(r, 'resolved'),
                                icon: Icon(
                                  AppIcons.check,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(
                                  host.context.l10n.markResolved,
                                ),
                              ),
                            ] else
                              OutlinedButton.icon(
                                onPressed: () => resolve(r, 'open'),
                                icon: Icon(
                                  AppIcons.undo2,
                                  size: host.context.iconSize(18),
                                ),
                                label: AdminText(host.context.l10n.reopen),
                              ),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
      ),
    ],
  );
}
