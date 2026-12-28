import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';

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
        (q.isEmpty || '${t['name']} ${t['handle']} ${t['username']} ${t['skills']}'.toLowerCase().contains(q));
  }).toList();
  int count(String s) => all.where((t) => '${t['status']}' == s).length;
  final skills = <String, double>{};
  for (final t in all) {
    for (final skill in stringList(t['skills'])) {
      skills[skill] = (skills[skill] ?? 0) + 1;
    }
  }
  final palette = chartPalette(host.context);
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.reviewStatus,
          child: DonutPanel(
            size: 132,
            center: '${all.length}',
            caption: 'people',
            slices: [
              ChartSlice(host.context.l10n.pending, count('pending').toDouble(), AppColors.warningOf(host.context)),
              ChartSlice(host.context.l10n.approved, count('approved').toDouble(), AppColors.successOf(host.context)),
              ChartSlice(host.context.l10n.denied, count('rejected').toDouble(), AppColors.dangerOf(host.context)),
            ],
          ),
        ),
        ConsoleSection(
          title: host.context.l10n.mostOfferedSkills,
          child: BarList(
            maxItems: 4,
            empty: host.context.l10n.nobodyListsSkillsYet,
            items: [
              for (final e in skills.entries) ChartSlice(e.key, e.value, palette[2], display: '${e.value.round()}'),
            ],
          ),
        ),
      ],
    ),
    children: [
      host.searchBar(host.context.l10n.searchNameUsernameOrSkills),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('pending', host.context.l10n.pending, count: count('pending'), icon: AppIcons.hourglass),
          ConsoleFilter('approved', host.context.l10n.approved, count: count('approved'), icon: AppIcons.badgeCheck),
          ConsoleFilter('rejected', host.context.l10n.denied, count: count('rejected'), icon: AppIcons.blocked),
          ConsoleFilter('all', host.context.l10n.all, count: all.length),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: all.isEmpty
            ? host.context.l10n.noHireableTalentMatchesThisStatus
            : host.context.l10n.noPeopleMatchYourSearch,
        columns: [
          ConsoleColumn(host.context.l10n.person, width: 230),
          ConsoleColumn(host.context.l10n.skills, width: 300),
          ConsoleColumn(host.context.l10n.rate, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.status, width: 110),
          ConsoleColumn(host.context.l10n.actions, width: 172, align: TextAlign.end),
        ],
        rows: [
          for (final t in rows)
            [
              host.personCell(
                '${t['name'] ?? t['display_name'] ?? 'Person'}',
                atName(t['handle'] ?? t['username'] ?? 'unknown'),
                avatar: avatarOf(t),
              ),
              Wrap(
                spacing: host.context.space(4),
                runSpacing: host.context.space(4),
                children: [
                  for (final skill in stringList(t['skills']).take(3)) AppTag(skill),
                  if (stringList(t['skills']).length > 3) AppTag('+${stringList(t['skills']).length - 3}'),
                ],
              ),
              ConsoleText(credits(t['rate'] ?? t['hourly_rate']), textAlign: TextAlign.end),
              ConsoleStatus('${t['status'] ?? 'pending'}'),
              RowActions([
                if ('${t['status']}' != 'approved')
                  RowAction(
                    host.context.l10n.approve,
                    AppIcons.check,
                    () => host.widget.onDirectAction('users', 'account_update', {
                      'account': t['id'],
                      'profile': {'marketStatus': 'approved'},
                    }),
                    first: true,
                  ),
                if ('${t['status']}' != 'rejected')
                  RowAction(
                    host.context.l10n.deny,
                    AppIcons.blocked,
                    () => host.widget.onDirectAction('users', 'account_update', {
                      'account': t['id'],
                      'profile': {'marketStatus': 'rejected'},
                    }),
                    danger: true,
                  ),
              ]),
            ],
        ],
      ),
    ],
  );
}

Widget talentRequestsPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final all = asJsonMaps(asJsonMap(host.widget.results['talent.admin_requests'])['requests']);
  final keys = asJsonMaps(asJsonMap(host.widget.results['talent.partner_keys'])['keys']);
  int count(String s) => all.where((r) => '${r['status']}' == s).length;
  final status = const ['open', 'closed', 'hidden', 'deleted', 'all'].contains(host.filter) ? host.filter : 'all';
  final q = host.search.text.toLowerCase().trim();
  final rows = all.where((r) {
    final s = '${r['status']}';
    return (status == 'all' ? s != 'deleted' : s == status) &&
        (q.isEmpty ||
            '${r['title']} ${r['category']} ${r['company']} ${r['owner_handle']} ${stringList(r['skills']).join(' ')}'
                .toLowerCase()
                .contains(q));
  }).toList()..sort((a, b) => '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'));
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
      await host.widget.onDirectAction('talent', 'admin_request_status', {'id': r['id'], 'status': to});
    } catch (_) {
      // The console reports the error.
    }
  }

  final activeKeys = keys.where((k) => '${k['status']}' == 'active').length;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        maxColumns: 3,
        children: [
          ConsoleFigure(
            label: host.context.l10n.openRequests,
            value: '${count('open')}',
            hint: host.context.l10n.whatPartnersReadNow,
            icon: AppIcons.briefcase,
            tone: AppColors.successOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.takenDown,
            value: '${count('hidden')}',
            hint: host.context.l10n.removedByAnAdmin,
            icon: AppIcons.eyeOff,
            tone: count('hidden') == 0 ? null : AppColors.warningOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.partnerKeys,
            value: '$activeKeys',
            hint: '${keys.length - activeKeys} revoked',
            icon: AppIcons.keyRound,
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(host.context.l10n.searchTitleCategoryCompanyOrPoster),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: status,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.all, count: all.where((r) => '${r['status']}' != 'deleted').length),
          ConsoleFilter('open', host.context.l10n.open, count: count('open')),
          ConsoleFilter('closed', host.context.l10n.closed, count: count('closed')),
          ConsoleFilter('hidden', host.context.l10n.takenDown, count: count('hidden')),
          ConsoleFilter('deleted', host.context.l10n.deleted, count: count('deleted')),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      ConsoleList(
        title: host.context.l10n.requests,
        rows: [
          for (final r in rows)
            ConsoleFold(
              leading: AppAvatar('${r['title']}', icon: AppIcons.briefcase, size: 40),
              title: '${r['title']}',
              subtitle:
                  '${r['category']} · ${budget(r)} · ${atName(r['owner_handle'] ?? '—')} · ${adminDate(r['created_at'])}',
              status: '${r['status']}' == 'hidden' ? 'removed' : '${r['status']}',
              children: [
                ConsoleFact(host.context.l10n.company, '${r['company'] ?? '—'}'),
                if ('${r['timeline'] ?? ''}'.isNotEmpty)
                  ConsoleFact(
                    host.context.l10n.timeline,
                    humanKey('${r['timeline']}'.replaceAll('lt_', 'under ')).toLowerCase(),
                  ),
                if (stringList(r['skills']).isNotEmpty)
                  ConsoleFact(host.context.l10n.skills, stringList(r['skills']).join(', ')),
                SizedBox(height: host.context.space(6)),
                KeyedSubtree(
                  key: PageStorageKey<String>('request:${r['id']}'),
                  child: SelectableText(
                    '${r['description'] ?? ''}',
                    style: TextStyle(fontSize: host.context.text.label, color: scheme.onSurface),
                  ),
                ),
                if ('${r['status']}' != 'deleted') ...[
                  SizedBox(height: host.context.space(10)),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: '${r['status']}' == 'hidden'
                        ? OutlinedButton.icon(
                            onPressed: () => setStatus(r, 'open'),
                            icon: Icon(AppIcons.undo2, size: host.context.iconSize(18)),
                            label: ConsoleText(host.context.l10n.restore),
                          )
                        : OutlinedButton.icon(
                            onPressed: () => setStatus(r, 'hidden'),
                            icon: Icon(AppIcons.eyeOff, size: host.context.iconSize(18)),
                            label: ConsoleText(host.context.l10n.takeDown),
                          ),
                  ),
                ],
              ],
            ),
        ],
        empty: host.context.l10n.noRequests,
        emptyText: host.context.l10n.jobsPeoplePostForTalentShow,
        emptyIcon: AppIcons.briefcase,
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleSection(
        title: host.context.l10n.partnerKeys,
        subtitle: host.context.l10n.partnersReadTheOpenRequestsOn,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: host.context.insets(const EdgeInsets.fromLTRB(8, 8, 8, 4)),
              child: FilledButton.icon(
                onPressed: () => createPartnerKey(host),
                icon: Icon(AppIcons.plus, size: host.context.iconSize(18)),
                label: ConsoleText(host.context.l10n.newPartnerKey),
              ),
            ),
            if (keys.isEmpty)
              Padding(
                padding: host.context.insets(const EdgeInsets.all(12)),
                child: ConsoleText(host.context.l10n.noPartnerKeysYet, style: host.muted()),
              )
            else
              for (final k in keys)
                ConsoleRow(
                  leading: AppAvatar('${k['name']}', size: 36, icon: AppIcons.keyRound),
                  title: '${k['name']}',
                  subtitle: host.context.l10n.partnerKeyUsage(
                    '${k['prefix']}',
                    '${k['last4']}',
                    '${integer(k['requests'])}',
                    adminDate(k['last_used_at']),
                  ),
                  copyable: true,
                  status: '${k['status']}',
                  end: '${k['status']}' == 'active'
                      ? RowButton(onPressed: () => revokePartnerKey(host, k), label: host.context.l10n.revoke)
                      : null,
                ),
          ],
        ),
      ),
    ],
  );
}

Future<void> createPartnerKey(AdminPageHostState host) async {
  final name = await askText(
    host.context,
    title: host.context.l10n.newPartnerKey,
    label: host.context.l10n.partnerName,
    hint: host.context.l10n.acmeRecruiting,
    action: host.context.l10n.create,
  );
  if (name == null || !host.mounted) return;
  dynamic result;
  try {
    result = await host.widget.onDirectAction('talent', 'partner_key_create', {'name': name});
  } catch (_) {
    return; // The console reports the error.
  }
  final secret = '${asJsonMap(result)['secret'] ?? ''}';
  if (secret.isEmpty || !host.mounted) return;
  await showNote(
    host.context,
    title: host.context.l10n.copyTheKeyNow,
    text: host.context.l10n.itIsShownOnlyThisOnce,
    children: [CopyBox(secret)],
  );
}

Future<void> revokePartnerKey(AdminPageHostState host, Map<String, dynamic> key) async {
  final ok = await askFirst(
    host.context,
    title: host.context.l10n.revoke2("${key['name']}"),
    text: host.context.l10n.thePartnerCanNoLongerRead,
    action: host.context.l10n.revoke,
    danger: true,
  );
  if (!ok) return;
  try {
    await host.widget.onDirectAction('talent', 'partner_key_revoke', {'id': key['id']});
  } catch (_) {
    // The console reports the error.
  }
}
