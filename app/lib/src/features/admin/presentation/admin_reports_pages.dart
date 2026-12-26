import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/page_parts.dart';
import 'admin_cards.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_content.dart';
import 'admin_widgets.dart';

Widget buildChatReportsPage(AdminPageContentState state) {
    final scheme = Theme.of(state.context).colorScheme;
    final response = asJsonMap(state.widget.results['users.admin_chat_reports']);
    final reports = asJsonMaps(response['reports']);
    final open = integer(response['open']);
    const statuses = ['open', 'resolved', 'dismissed', 'all'];
    final status = state.reportStatus;
    String person(dynamic ref) {
      final m = asJsonMap(ref);
      final name = '${m['display_name'] ?? ''}'.trim();
      final handle = '${m['handle'] ?? ''}'.trim();
      if (name.isNotEmpty && handle.isNotEmpty) return '$name (@$handle)';
      return name.isNotEmpty
          ? name
          : handle.isNotEmpty
          ? '@$handle'
          : state.context.l10n.unknown;
    }

    Future<void> resolve(Map<String, dynamic> r, String to) async {
      try {
        await state.widget.onDirectAction('users', 'admin_chat_report_resolve', {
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
              label: state.context.l10n.openReports,
              value: '$open',
              hint: open == 0
                  ? state.context.l10n.nothingWaitsForADecision
                  : state.context.l10n.readTheCopiedMessagesThenResolve,
              icon: AppIcons.flag,
              tone: open == 0 ? AppColors.successOf(state.context) : AppColors.warningOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.shown,
              value: '${reports.length}',
              hint: status == 'all' ? state.context.l10n.everyReport : state.context.l10n.reports(status),
              icon: AppIcons.inbox,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in statuses)
              ChoiceChip(
                label: AdminText(s[0].toUpperCase() + s.substring(1)),
                selected: s == status,
                onSelected: (_) {
                  state.update(() => state.reportStatus = s);
                  state.widget.onQuery?.call('users.admin_chat_reports', {
                    'status': s,
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        AdminSectionCard(
          title: state.context.l10n.reports2,
          icon: AppIcons.flag,
          subtitle:
              state.context.l10n.eachReportCarriesACopyOf,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: reports.isEmpty
              ? AdminEmptyState(
                  state.context.l10n.noReports,
                  state.context.l10n.whatPeopleReportInTheirChats,
                  icon: AppIcons.flag,
                )
              : Column(
                  children: [
                    for (final r in reports)
                      ExpansionTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        collapsedShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        leading: AdminAvatar(
                          person(r['reported']),
                          icon: AppIcons.flag,
                          size: 40,
                          avatar: avatarOf(r['reported']),
                        ),
                        title: AdminText(
                          '${humanKey('${r['reason'] ?? 'other'}')} · ${r['kind'] == 'message' ? 'a message' : 'a chat'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: AdminText(
                          state.context.l10n.aboutBy(person(r['reported']), person(r['reporter']), adminDate(r['created_at'])),
                        ),
                        trailing: AdminStatusPill('${r['status'] ?? 'open'}'),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          14,
                        ),
                        children: [
                          AdminKeyValue(
                            state.context.l10n.where,
                            r['direct'] == true || r['room_id'] == null
                                ? 'Direct chat'
                                : '${r['space_name'] ?? 'Room'}',
                          ),
                          if ('${r['note'] ?? ''}'.isNotEmpty)
                            AdminKeyValue(state.context.l10n.note, '${r['note']}'),
                          if (r['resolved_by'] != null)
                            AdminKeyValue(
                              state.context.l10n.decidedBy,
                              '${r['resolved_by'] is Map ? person(r['resolved_by']) : 'An admin'} · ${adminDate(r['resolved_at'])}',
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: AdminText(
                              'Messages',
                              style: SectionTitle.styleOf(state.context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final m in asJsonMaps(r['evidence']))
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: '${m['id']}' == '${r['message_id']}'
                                    ? scheme.errorContainer
                                    : state.context.surfaceColor(SurfaceRole.inset),
                                borderRadius: BorderRadius.circular(AppShape.innerOf(state.context),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AdminText(
                                    '${person(m['sender'])} · ${adminDate(m['created_at'])}${m['edited_at'] != null ? ' · edited' : ''}',
                                    style: TextStyle(
                                      fontSize: AppText.small,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  KeyedSubtree(
                                    key: PageStorageKey<String>(
                                      'evidence:${r['id']}:${m['id']}',
                                    ),
                                    child: SelectableText(
                                      '${m['body'] ?? ''}'.isEmpty
                                          ? state.context.l10n.attachmentS("${m['attachments'] ?? 0}")
                                          : '${m['body']}',
                                      style: const TextStyle(fontSize: AppText.label),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if ('${r['status']}' == 'open') ...[
                                OutlinedButton.icon(
                                  onPressed: () => resolve(r, 'dismissed'),
                                  icon: const Icon(
                                    AppIcons.circleMinus,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.dismiss),
                                ),
                                FilledButton.icon(
                                  onPressed: () => resolve(r, 'resolved'),
                                  icon: const Icon(
                                    AppIcons.check,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.markResolved),
                                ),
                              ] else
                                OutlinedButton.icon(
                                  onPressed: () => resolve(r, 'open'),
                                  icon: const Icon(
                                    AppIcons.undo2,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.reopen),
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

Widget buildPostReportsPage(AdminPageContentState state) {
    final scheme = Theme.of(state.context).colorScheme;
    final response = asJsonMap(state.widget.results['posts.admin_post_reports']);
    final reports = asJsonMaps(response['reports']);
    final open = integer(response['open']);
    const statuses = ['open', 'resolved', 'dismissed', 'all'];
    final status = state.postReportStatus;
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
          : state.context.l10n.unknown;
    }

    Future<void> resolve(
      Map<String, dynamic> r,
      String to, {
      bool remove = false,
    }) async {
      try {
        await state.widget.onDirectAction('posts', 'admin_post_report_resolve', {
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
              label: state.context.l10n.openReports,
              value: '$open',
              hint: open == 0
                  ? state.context.l10n.nothingWaitsForADecision
                  : state.context.l10n.readTheReportedPostThenRemove,
              icon: AppIcons.circleAlert,
              tone: open == 0 ? AppColors.successOf(state.context) : AppColors.warningOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.shown,
              value: '${reports.length}',
              hint: status == 'all' ? state.context.l10n.everyReport : state.context.l10n.reports(status),
              icon: AppIcons.inbox,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in statuses)
              ChoiceChip(
                label: AdminText(s[0].toUpperCase() + s.substring(1)),
                selected: s == status,
                onSelected: (_) {
                  state.update(() => state.postReportStatus = s);
                  state.widget.onQuery?.call('posts.admin_post_reports', {
                    'status': s,
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        AdminSectionCard(
          title: state.context.l10n.reports2,
          icon: AppIcons.circleAlert,
          subtitle:
              state.context.l10n.eachReportCarriesACopyOf2,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: reports.isEmpty
              ? AdminEmptyState(
                  state.context.l10n.noReports,
                  state.context.l10n.postsPeopleReportInTheFeed,
                  icon: AppIcons.circleAlert,
                )
              : Column(
                  children: [
                    for (final r in reports)
                      ExpansionTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        collapsedShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        leading: AdminAvatar(
                          person(r['accused']),
                          icon: AppIcons.circleAlert,
                          size: 40,
                          avatar: avatarOf(r['accused']),
                        ),
                        title: AdminText(
                          r['deleted'] == true ? state.context.l10n.reasonOnAPostRemoved(humanKey('${r['reason'] ?? 'other'}')) : state.context.l10n.reasonOnAPost(humanKey('${r['reason'] ?? 'other'}')),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: AdminText(
                          state.context.l10n.byReportedBy(person(r['accused']), person(r['reporter']), adminDate(r['created_at'])),
                        ),
                        trailing: AdminStatusPill('${r['status'] ?? 'open'}'),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          14,
                        ),
                        children: [
                          if ('${r['note'] ?? ''}'.isNotEmpty)
                            AdminKeyValue(state.context.l10n.note, '${r['note']}'),
                          if (r['resolved_by'] != null)
                            AdminKeyValue(
                              state.context.l10n.decidedBy,
                              '${person(r['resolved_by'])} · ${adminDate(r['resolved_at'])}',
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: AdminText(
                              state.context.l10n.reportedPost,
                              style: SectionTitle.styleOf(state.context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(AppShape.innerOf(state.context),
                              ),
                            ),
                            child: KeyedSubtree(
                              key: PageStorageKey<String>(
                                'post-report:${r['id']}',
                              ),
                              child: SelectableText(
                                '${r['body'] ?? ''}',
                                style: const TextStyle(fontSize: AppText.label),
                              ),
                            ),
                          ),
                          if (r['current_body'] != null &&
                              '${r['current_body']}' != '${r['body']}') ...[
                            const SizedBox(height: 6),
                            AdminKeyValue(
                              state.context.l10n.editedSince,
                              '${r['current_body']}',
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if ('${r['status']}' == 'open') ...[
                                OutlinedButton.icon(
                                  onPressed: () => resolve(r, 'dismissed'),
                                  icon: const Icon(
                                    AppIcons.circleMinus,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.dismiss),
                                ),
                                if (r['deleted'] != true)
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        resolve(r, 'resolved', remove: true),
                                    icon: const Icon(
                                      AppIcons.trash2,
                                      size: 18,
                                    ),
                                    label: AdminText(state.context.l10n.removePost),
                                  ),
                                FilledButton.icon(
                                  onPressed: () => resolve(r, 'resolved'),
                                  icon: const Icon(
                                    AppIcons.check,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.markResolved),
                                ),
                              ] else
                                OutlinedButton.icon(
                                  onPressed: () => resolve(r, 'open'),
                                  icon: const Icon(
                                    AppIcons.undo2,
                                    size: 18,
                                  ),
                                  label: AdminText(state.context.l10n.reopen),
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
