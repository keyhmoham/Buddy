import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';
import '../../../shared/widgets/avatar.dart';

Widget talentPage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['users.accounts_list']);
  final all = asJsonMaps(response['accounts'])
      .where((account) => asJsonMap(account['profile'])['hireable'] == true)
      .map((account) {
        final profile = asJsonMap(account['profile']);
        return <String, dynamic>{
          ...account,
          'name': profile['displayName'] ?? displayName(account),
          'skills': profile['skills'] ?? const <String>[],
          'rate': profile['rate'] ?? profile['hourlyRate'],
          'status': '${profile['marketStatus'] ?? 'pending'}' == 'denied'
              ? 'rejected'
              : '${profile['marketStatus'] ?? 'pending'}',
        };
      })
      .toList();
  final q = host.search.text.toLowerCase().trim();
  final rows = all.where((t) {
    final status = '${t['status'] ?? 'pending'}';
    return (host.filter == 'all' || host.filter == status) &&
        (q.isEmpty ||
            '${t['name']} ${t['handle']} ${t['username']} ${t['skills']}'
                .toLowerCase()
                .contains(q));
  }).toList();
  int count(String s) => all.where((t) => '${t['status']}' == s).length;
  final skills = <String, double>{};
  for (final t in all) {
    for (final skill in stringList(t['skills'])) {
      skills[skill] = (skills[skill] ?? 0) + 1;
    }
  }
  final palette = adminPalette(host.context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 2,
        minTileWidth: 340,
        children: [
          AdminSectionCard(
            title: host.context.l10n.reviewStatus,
            icon: AppIcons.idCard,
            child: AdminDonutPanel(
              size: 132,
              center: '${all.length}',
              caption: 'people',
              slices: [
                AdminChartSlice(
                  host.context.l10n.pending,
                  count('pending').toDouble(),
                  AppColors.warningOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.approved,
                  count('approved').toDouble(),
                  AppColors.successOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.denied,
                  count('rejected').toDouble(),
                  AppColors.dangerOf(host.context),
                ),
              ],
            ),
          ),
          AdminSectionCard(
            title: host.context.l10n.mostOfferedSkills,
            icon: AppIcons.brain,
            child: AdminBarList(
              maxItems: 4,
              empty: host.context.l10n.nobodyListsSkillsYet,
              items: [
                for (final e in skills.entries)
                  AdminChartSlice(
                    e.key,
                    e.value,
                    palette[2],
                    display: '${e.value.round()}',
                  ),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.searchNameUsernameOrSkills,
        onChanged: (_) => host.update(() {}),
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption(
            'pending',
            host.context.l10n.pending,
            count: count('pending'),
            icon: AppIcons.hourglass,
          ),
          AdminFilterOption(
            'approved',
            host.context.l10n.approved,
            count: count('approved'),
            icon: AppIcons.badgeCheck,
          ),
          AdminFilterOption(
            'rejected',
            host.context.l10n.denied,
            count: count('rejected'),
            icon: AppIcons.blocked,
          ),
          AdminFilterOption('all', host.context.l10n.all, count: all.length),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      AdminDataTable(
        empty: all.isEmpty
            ? host.context.l10n.noHireableTalentMatchesThisStatus
            : host.context.l10n.noPeopleMatchYourSearch,
        columns: [
          AdminTableColumn(host.context.l10n.person, width: 230),
          AdminTableColumn(host.context.l10n.skills, width: 300),
          AdminTableColumn(
            host.context.l10n.rate,
            width: 110,
            align: TextAlign.end,
          ),
          AdminTableColumn(host.context.l10n.status, width: 110),
          AdminTableColumn(
            host.context.l10n.actions,
            width: 200,
            align: TextAlign.end,
          ),
        ],
        rows: [
          for (final t in rows)
            [
              host.personCell(
                '${t['name'] ?? t['display_name'] ?? 'Person'}',
                '@${t['handle'] ?? t['username'] ?? 'unknown'}',
                avatar: avatarOf(t),
              ),
              Wrap(
                spacing: host.context.space(4),
                runSpacing: host.context.space(4),
                children: [
                  for (final skill in stringList(t['skills']).take(3))
                    AdminPageContentTag(skill),
                  if (stringList(t['skills']).length > 3)
                    AdminPageContentTag(
                      '+${stringList(t['skills']).length - 3}',
                    ),
                ],
              ),
              AdminText(
                credits(t['rate'] ?? t['hourly_rate']),
                textAlign: TextAlign.end,
              ),
              AdminStatusPill('${t['status'] ?? 'pending'}'),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: host.context.space(4),
                children: [
                  if ('${t['status']}' != 'approved')
                    FilledButton.tonalIcon(
                      onPressed: () => host.widget.onDirectAction(
                        'users',
                        'account_update',
                        {
                          'account': t['id'],
                          'profile': {'marketStatus': 'approved'},
                        },
                      ),
                      icon: Icon(
                        AppIcons.check,
                        size: host.context.iconSize(18),
                      ),
                      label: AdminText(host.context.l10n.approve),
                    ),
                  if ('${t['status']}' != 'rejected')
                    IconButton(
                      tooltip: host.context.l10n.deny,
                      onPressed: () => host.widget.onDirectAction(
                        'users',
                        'account_update',
                        {
                          'account': t['id'],
                          'profile': {'marketStatus': 'rejected'},
                        },
                      ),
                      icon: Icon(
                        AppIcons.blocked,
                        size: host.context.iconSize(18),
                        color: AppColors.dangerOf(host.context),
                      ),
                    ),
                ],
              ),
            ],
        ],
      ),
    ],
  );
}

Widget talentRequestsPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final all = asJsonMaps(
    asJsonMap(host.widget.results['talent.admin_requests'])['requests'],
  );
  final keys = asJsonMaps(
    asJsonMap(host.widget.results['talent.partner_keys'])['keys'],
  );
  int count(String s) => all.where((r) => '${r['status']}' == s).length;
  final status =
      const ['open', 'closed', 'hidden', 'deleted', 'all'].contains(host.filter)
      ? host.filter
      : 'all';
  final q = host.search.text.toLowerCase().trim();
  final rows =
      all.where((r) {
        final s = '${r['status']}';
        return (status == 'all' ? s != 'deleted' : s == status) &&
            (q.isEmpty ||
                '${r['title']} ${r['category']} ${r['company']} ${r['owner_handle']} ${stringList(r['skills']).join(' ')}'
                    .toLowerCase()
                    .contains(q));
      }).toList()..sort(
        (a, b) =>
            '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'),
      );
  String budget(Map<String, dynamic> r) {
    final amount = compactDecimal(asJsonNum(r['budget_amount']), decimals: 2);
    return switch ('${r['budget_type']}') {
      'hourly' => host.context.l10n.hour(amount),
      'monthly' => host.context.l10n.month(amount),
      _ => host.context.l10n.fixed(amount),
    };
  }

  Future<void> setStatus(Map<String, dynamic> r, String to) async {
    try {
      await host.widget.onDirectAction('talent', 'admin_request_status', {
        'id': r['id'],
        'status': to,
      });
    } catch (_) {
      // The console reports the error.
    }
  }

  final activeKeys = keys.where((k) => '${k['status']}' == 'active').length;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 3,
        children: [
          AdminStatCard(
            label: host.context.l10n.openRequests,
            value: '${count('open')}',
            hint: host.context.l10n.whatPartnersReadNow,
            icon: AppIcons.briefcase,
            tone: AppColors.successOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.takenDown,
            value: '${count('hidden')}',
            hint: host.context.l10n.removedByAnAdmin,
            icon: AppIcons.eyeOff,
            tone: count('hidden') == 0
                ? null
                : AppColors.warningOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.partnerKeys,
            value: '$activeKeys',
            hint: '${keys.length - activeKeys} revoked',
            icon: AppIcons.keyRound,
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.toolbar(
        AdminSearchField(
          controller: host.search,
          hint: host.context.l10n.searchTitleCategoryCompanyOrPoster,
          onChanged: (_) => host.update(() {}),
        ),
        const [],
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: status,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption(
            'all',
            host.context.l10n.all,
            count: all.where((r) => '${r['status']}' != 'deleted').length,
          ),
          AdminFilterOption(
            'open',
            host.context.l10n.open,
            count: count('open'),
          ),
          AdminFilterOption(
            'closed',
            host.context.l10n.closed,
            count: count('closed'),
          ),
          AdminFilterOption(
            'hidden',
            host.context.l10n.takenDown,
            count: count('hidden'),
          ),
          AdminFilterOption(
            'deleted',
            host.context.l10n.deleted,
            count: count('deleted'),
          ),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      AdminSectionCard(
        title: host.context.l10n.requests,
        icon: AppIcons.briefcase,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: rows.isEmpty
            ? AdminEmptyState(
                host.context.l10n.noRequests,
                host.context.l10n.jobsPeoplePostForTalentShow,
                icon: AppIcons.briefcase,
              )
            : Column(
                children: [
                  for (final r in rows)
                    ExpansionTile(
                      shape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      collapsedShape: host.context.style.shape(
                        AppShape.controlOf(host.context),
                      ),
                      leading: AppAvatar(
                        '${r['title']}',
                        icon: AppIcons.briefcase,
                        size: 40,
                      ),
                      title: AdminText(
                        '${r['title']}',
                        style: TextStyle(fontWeight: host.context.weight(700)),
                      ),
                      subtitle: AdminText(
                        '${r['category']} · ${budget(r)} · @${r['owner_handle'] ?? '—'} · ${adminDate(r['created_at'])}',
                      ),
                      trailing: AdminStatusPill(
                        '${r['status']}' == 'hidden'
                            ? 'removed'
                            : '${r['status']}',
                      ),
                      childrenPadding: host.context.insets(
                        const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AdminKeyValue(
                          host.context.l10n.company,
                          '${r['company'] ?? '—'}',
                        ),
                        if ('${r['timeline'] ?? ''}'.isNotEmpty)
                          AdminKeyValue(
                            host.context.l10n.timeline,
                            humanKey(
                              '${r['timeline']}'.replaceAll('lt_', 'under '),
                            ).toLowerCase(),
                          ),
                        if (stringList(r['skills']).isNotEmpty)
                          AdminKeyValue(
                            host.context.l10n.skills,
                            stringList(r['skills']).join(', '),
                          ),
                        SizedBox(height: host.context.space(6)),
                        KeyedSubtree(
                          key: PageStorageKey<String>('request:${r['id']}'),
                          child: SelectableText(
                            '${r['description'] ?? ''}',
                            style: TextStyle(
                              fontSize: host.context.text.label,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        if ('${r['status']}' != 'deleted') ...[
                          SizedBox(height: host.context.space(10)),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: '${r['status']}' == 'hidden'
                                ? OutlinedButton.icon(
                                    onPressed: () => setStatus(r, 'open'),
                                    icon: Icon(
                                      AppIcons.undo2,
                                      size: host.context.iconSize(18),
                                    ),
                                    label: AdminText(host.context.l10n.restore),
                                  )
                                : OutlinedButton.icon(
                                    onPressed: () => setStatus(r, 'hidden'),
                                    icon: Icon(
                                      AppIcons.eyeOff,
                                      size: host.context.iconSize(18),
                                    ),
                                    label: AdminText(
                                      host.context.l10n.takeDown,
                                    ),
                                  ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
      ),
      SizedBox(height: host.context.space(16)),
      AdminSectionCard(
        title: host.context.l10n.partnerKeys,
        icon: AppIcons.keyRound,
        subtitle: host.context.l10n.partnersReadTheOpenRequestsOn,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: host.context.insets(
                const EdgeInsets.fromLTRB(8, 8, 8, 4),
              ),
              child: FilledButton.icon(
                onPressed: () => createPartnerKey(host),
                icon: Icon(AppIcons.plus, size: host.context.iconSize(18)),
                label: AdminText(host.context.l10n.newPartnerKey),
              ),
            ),
            if (keys.isEmpty)
              Padding(
                padding: host.context.insets(const EdgeInsets.all(12)),
                child: AdminText(
                  host.context.l10n.noPartnerKeysYet,
                  style: host.muted(),
                ),
              )
            else
              for (final k in keys)
                host.adaptiveTile(
                  leading: AppAvatar(
                    '${k['name']}',
                    size: 36,
                    icon: AppIcons.keyRound,
                  ),
                  title: AdminText(
                    '${k['name']}',
                    style: TextStyle(fontWeight: host.context.weight(700)),
                  ),
                  subtitle: SelectableText(
                    host.context.l10n.partnerKeyUsage(
                      '${k['prefix']}',
                      '${k['last4']}',
                      '${integer(k['requests'])}',
                      '${adminDate(k['last_used_at'])}',
                    ),
                  ),
                  actions: [
                    AdminStatusPill('${k['status']}'),
                    if ('${k['status']}' == 'active')
                      TextButton(
                        onPressed: () => revokePartnerKey(host, k),
                        child: AdminText(host.context.l10n.revoke),
                      ),
                  ],
                ),
          ],
        ),
      ),
    ],
  );
}

Future<void> createPartnerKey(AdminPageHostState host) async {
  final controller = TextEditingController();
  final name = await showAppDialog<String>(
    context: host.context,
    builder: (context) => AlertDialog(
      icon: const Icon(AppIcons.keyRound),
      title: AdminText(context.l10n.newPartnerKey),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: context.l10n.partnerName,
          hintText: context.l10n.acmeRecruiting,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: AdminText(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: AdminText(context.l10n.create),
        ),
      ],
    ),
  );
  controller.dispose();
  if (name == null || name.trim().isEmpty || !host.mounted) return;
  dynamic result;
  try {
    result = await host.widget.onDirectAction('talent', 'partner_key_create', {
      'name': name.trim(),
    });
  } catch (_) {
    return; // The console reports the error.
  }
  final secret = '${asJsonMap(result)['secret'] ?? ''}';
  if (secret.isEmpty || !host.mounted) return;
  await showAppDialog<void>(
    context: host.context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      icon: const Icon(AppIcons.keyRound),
      title: AdminText(context.l10n.copyTheKeyNow),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminText(context.l10n.itIsShownOnlyThisOnce),
          SizedBox(height: context.space(12)),
          SelectableText(
            secret,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: context.text.label,
            ),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () => Clipboard.setData(ClipboardData(text: secret)),
          icon: Icon(AppIcons.copy, size: context.iconSize(18)),
          label: AdminText(context.l10n.copy),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: AdminText(context.l10n.done),
        ),
      ],
    ),
  );
}

Future<void> revokePartnerKey(
  AdminPageHostState host,
  Map<String, dynamic> key,
) async {
  final ok = await showAppDialog<bool>(
    context: host.context,
    builder: (context) => AlertDialog(
      icon: const Icon(AppIcons.keyRound),
      title: AdminText(context.l10n.revoke2("${key['name']}")),
      content: AdminText(context.l10n.thePartnerCanNoLongerRead),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: AdminText(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: AdminText(context.l10n.revoke),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await host.widget.onDirectAction('talent', 'partner_key_revoke', {
      'id': key['id'],
    });
  } catch (_) {
    // The console reports the error.
  }
}
