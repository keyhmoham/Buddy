import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_tiles.dart';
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
import 'admin_project_page.dart';
import 'admin_user_page.dart';

Widget overviewPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final stats = asJsonMap(host.widget.results['admin.stats']);
  final counters = asJsonMap(stats['counters']).isNotEmpty ? asJsonMap(stats['counters']) : stats;
  final health = asJsonMap(host.widget.results['admin.health']);
  final counts = asJsonMap(health['counts']);
  final runs = asJsonMaps(asJsonMap(host.widget.results['admin.runs_list'])['runs']);
  final payouts = asJsonMaps(
    asJsonMap(host.widget.results['finance.payouts_list'])['payouts'] ??
        asJsonMap(host.widget.results['finance.payouts_list'])['requests'],
  );
  final listings = asJsonMaps(asJsonMap(host.widget.results['market.catalog'])['listings']);
  final resources = asJsonMap(asJsonMap(host.widget.results['admin.node_stats'])['resources']);
  final pendingPayouts = payouts.where((p) => '${p['status']}' == 'pending').toList();
  final pendingListings = listings.where((l) => '${l['status']}' == 'pending').length;
  final fail = integer(counts['fail']);
  final warn = integer(counts['warn']);
  final ok = integer(counts['ok']);
  final runTones = <StatusTone, int>{};
  for (final r in runs) {
    final tone = statusTone('${r['status']}');
    runTones[tone] = (runTones[tone] ?? 0) + 1;
  }
  final failedRuns = runTones[StatusTone.bad] ?? 0;
  final needs = <({String text, String target, bool bad, IconData icon})>[
    if (fail > 0)
      (
        text: '$fail deploy ${fail == 1 ? 'check needs' : 'checks need'} fixing',
        target: 'Health',
        bad: true,
        icon: AppIcons.shieldAlert,
      ),
    if (pendingPayouts.isNotEmpty)
      (
        text:
            '${pendingPayouts.length} payout ${pendingPayouts.length == 1 ? 'request' : 'requests'} · ${money(sumOf(pendingPayouts, 'amount'))}',
        target: 'Finance · Payouts',
        bad: false,
        icon: AppIcons.banknote,
      ),
    if (pendingListings > 0)
      (
        text: '$pendingListings marketplace ${pendingListings == 1 ? 'listing waits' : 'listings wait'} for review',
        target: 'Agents',
        bad: false,
        icon: AppIcons.messageSquareText,
      ),
    if (failedRuns > 0)
      (
        text: '$failedRuns agent ${failedRuns == 1 ? 'run' : 'runs'} failed recently',
        target: 'Projects',
        bad: true,
        icon: AppIcons.circleAlert,
      ),
    if (warn > 0)
      (
        text: '$warn deployment ${warn == 1 ? 'check is' : 'checks are'} worth a look',
        target: 'Health',
        bad: false,
        icon: AppIcons.lightbulb,
      ),
  ];
  final checks = ok + warn + fail;
  final score = checks == 0 ? 1.0 : ok / checks;
  final cores = asJsonNum(resources['cpu_cores'], fallback: 1);
  final load = doubleList(resources['load_avg']);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleSummary(
        title: needs.isEmpty
            ? host.context.l10n.allClear
            : '${needs.length} ${needs.length == 1 ? 'thing needs' : 'things need'} you',
        message: needs.isEmpty
            ? host.context.l10n.noReviewsPayoutsOrFailingChecks
            : host.context.l10n.startWithTheMostUrgentBelow,
        visual: ChartGauge(
          value: score,
          label: 'health',
          size: 128,
          color: fail > 0
              ? AppColors.dangerOf(host.context)
              : warn > 0
              ? AppColors.warningOf(host.context)
              : AppColors.successOf(host.context),
          display: checks == 0 ? '—' : '$ok/$checks',
        ),
      ),
      if (needs.isNotEmpty) ...[
        SizedBox(height: host.context.space(14)),
        ConsoleList(
          title: host.context.l10n.needsYou,
          rows: [
            for (final item in needs)
              ConsoleRow(
                leading: IconTile(item.icon, danger: item.bad, warning: !item.bad),
                title: item.text,
                subtitle: item.target,
                end: const RowArrow(),
                onTap: () => host.widget.onNavigate(item.target),
              ),
          ],
          empty: '',
        ),
      ],
      SizedBox(height: host.context.space(22)),
      ConsoleTitle(host.context.l10n.platform),
      ConsoleGrid(
        children: [
          ConsoleFigure(
            label: host.context.l10n.users,
            value: compact(counters['users'] ?? counters['accounts']),
            hint: host.context.l10n.accountsAndWallets,
            icon: AppIcons.people,
            onTap: () => host.widget.onNavigate(host.context.l10n.users),
          ),
          ConsoleFigure(
            label: host.context.l10n.projects2,
            value: compact(counters['projects'] ?? counters['spaces']),
            hint: host.context.l10n.workspacesAndMachines,
            icon: AppIcons.folder,
            tone: AppColors.cyanOf(host.context),
            onTap: () => host.widget.onNavigate(host.context.l10n.projects2),
          ),
          ConsoleFigure(
            label: host.context.l10n.agents,
            value: compact(counters['bots']),
            hint: host.context.l10n.agentsAndApps,
            icon: AppIcons.bot,
            tone: AppColors.successOf(host.context),
            onTap: () => host.widget.onNavigate(host.context.l10n.agents),
          ),
          ConsoleFigure(
            label: host.context.l10n.agentRuns,
            value: compact(counters['room_turns']),
            hint: host.context.l10n.turnsAcrossAllProjects,
            icon: AppIcons.circlePlay,
            tone: AppColors.warningOf(host.context),
            onTap: () => host.widget.onNavigate(host.context.l10n.projects2),
          ),
        ],
      ),
      SizedBox(height: host.context.space(22)),
      ConsoleGrid(
        maxColumns: 3,
        minTileWidth: 300,
        children: [
          ConsoleSection(
            title: host.context.l10n.deploymentChecks,
            more: host.context.l10n.open,
            onMore: () => host.widget.onNavigate(host.context.l10n.health),
            child: DonutPanel(
              size: 132,
              center: '$checks',
              caption: 'checks',
              slices: [
                ChartSlice(host.context.l10n.healthy, ok.toDouble(), AppColors.successOf(host.context)),
                ChartSlice(host.context.l10n.worthALook, warn.toDouble(), AppColors.warningOf(host.context)),
                ChartSlice(host.context.l10n.needFixing, fail.toDouble(), AppColors.dangerOf(host.context)),
              ],
            ),
          ),
          ConsoleSection(
            title: host.context.l10n.recentAgentRuns,
            child: DonutPanel(
              size: 132,
              center: '${runs.length}',
              caption: 'runs',
              emptyLabel: host.context.l10n.noRunsYet,
              slices: [
                ChartSlice(
                  host.context.l10n.finished,
                  (runTones[StatusTone.ok] ?? 0).toDouble(),
                  AppColors.successOf(host.context),
                ),
                ChartSlice(
                  host.context.l10n.inProgress,
                  (runTones[StatusTone.warn] ?? 0).toDouble(),
                  AppColors.cyanOf(host.context),
                ),
                ChartSlice(host.context.l10n.failed, failedRuns.toDouble(), AppColors.dangerOf(host.context)),
                ChartSlice(host.context.l10n.other, (runTones[StatusTone.neutral] ?? 0).toDouble(), scheme.outline),
              ],
            ),
          ),
          ConsoleSection(
            title: host.context.l10n.thisNode,
            more: host.context.l10n.live2,
            onMore: () => host.widget.onNavigate(host.context.l10n.nodeHost),
            child: resources.isEmpty
                ? ConsoleText(host.context.l10n.noHostReadingYet, style: host.muted())
                : Wrap(
                    alignment: WrapAlignment.spaceAround,
                    spacing: host.context.space(8),
                    runSpacing: host.context.space(8),
                    children: [
                      ChartGauge(
                        size: 96,
                        thickness: 10,
                        label: 'CPU',
                        value: (load.isEmpty ? 0 : load.first) / (cores == 0 ? 1 : cores),
                      ),
                      ChartGauge(
                        size: 96,
                        thickness: 10,
                        label: host.context.l10n.memory,
                        value: asJsonNum(resources['mem_used_percent']) / 100,
                      ),
                      ChartGauge(
                        size: 96,
                        thickness: 10,
                        label: host.context.l10n.disk,
                        value: asJsonNum(resources['disk_used_percent']) / 100,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    ],
  );
}

Widget usersPage(AdminPageHostState host) {
  final accounts = asJsonMaps(asJsonMap(host.widget.results['users.accounts_list'])['accounts']);
  final admins = asJsonMaps(asJsonMap(host.widget.results['admin.admins_list'])['admins']);
  final adminIds = admins.map((a) => '${a['id']}').toSet();
  bool isAdmin(Map<String, dynamic> a) =>
      a['is_admin'] == true || '${a['role']}' == 'admin' || adminIds.contains('${a['id']}');
  String status(Map<String, dynamic> a) => '${a['status'] ?? 'active'}'.toLowerCase();
  final q = host.search.text.trim().toLowerCase();
  final rows = accounts.where((a) {
    if (host.filter == 'admin' && !isAdmin(a)) return false;
    if (host.filter != 'all' && host.filter != 'admin' && host.filter != status(a)) {
      return false;
    }
    return q.isEmpty ||
        '${a['handle']} ${a['email']} ${a['id']} ${jsonEncode(a['profile'] ?? {})}'.toLowerCase().contains(q);
  }).toList();
  final active = accounts.where((a) => status(a) == 'active').length;
  final disabled = accounts.where((a) => status(a) == 'disabled').length;
  final pending = accounts.where((a) => status(a) == 'pending').length;
  final adminCount = accounts.where(isAdmin).length;
  final palette = chartPalette(host.context);
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.accounts,
          child: DonutPanel(
            size: 132,
            center: '${accounts.length}',
            caption: 'accounts',
            slices: [
              ChartSlice(host.context.l10n.active, active.toDouble(), AppColors.successOf(host.context)),
              ChartSlice(host.context.l10n.pending, pending.toDouble(), AppColors.warningOf(host.context)),
              ChartSlice(host.context.l10n.disabled, disabled.toDouble(), AppColors.dangerOf(host.context)),
            ],
          ),
        ),
        ConsoleSection(
          title: host.context.l10n.largestWallets,
          child: BarList(
            maxItems: 4,
            empty: host.context.l10n.noWalletHoldsCreditsYet,
            items: [
              for (var i = 0; i < accounts.length; i++)
                ChartSlice(
                  displayName(accounts[i]),
                  asJsonNum(accounts[i]['balance']),
                  palette[1],
                  display: credits(accounts[i]['balance']),
                ),
            ],
          ),
        ),
      ],
    ),
    children: [
      host.searchBar(host.context.l10n.searchNameHandleEmailOrUser),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.everyone, count: accounts.length),
          ConsoleFilter('active', host.context.l10n.active, count: active, icon: AppIcons.circleCheck),
          if (pending > 0)
            ConsoleFilter('pending', host.context.l10n.pending, count: pending, icon: AppIcons.hourglass),
          ConsoleFilter('disabled', host.context.l10n.blocked, count: disabled, icon: AppIcons.blocked),
          ConsoleFilter('admin', host.context.l10n.admins, count: adminCount, icon: AppIcons.shield),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: q.isEmpty ? host.context.l10n.noAccountsRegisteredYet : host.context.l10n.noUsersMatch,
        onRowTap: (index) => showUser(host, rows[index]),
        columns: [
          ConsoleColumn(host.context.l10n.user, width: 220),
          ConsoleColumn(host.context.l10n.email, width: 210),
          ConsoleColumn(host.context.l10n.role, width: 100),
          ConsoleColumn(host.context.l10n.status, width: 110),
          ConsoleColumn(host.context.l10n.balance, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.lastSeen2, width: 130),
          ConsoleColumn(host.context.l10n.actions, width: 172, align: TextAlign.end),
        ],
        rows: [
          for (final a in rows)
            [
              host.personCell(displayName(a), atName(a['handle'] ?? 'unknown'), avatar: avatarOf(a)),
              ConsoleText('${a['email'] ?? '—'}'),
              isAdmin(a) ? const RoleBadge(admin: true) : const RoleBadge(admin: false),
              ConsoleStatus(status(a)),
              ConsoleText(credits(a['balance']), textAlign: TextAlign.end),
              ConsoleText(adminDate(a['last_seen'] ?? a['created_at'])),
              RowActions([
                RowAction(host.context.l10n.editProfileAndAccess, AppIcons.pencil, () => editUser(host, a)),
                RowAction(
                  host.context.l10n.grantCredits,
                  AppIcons.creditCard,
                  () => host.widget.onAction('finance', 'wallet_mint', {'target': a['id'], '_name': displayName(a)}),
                ),
                RowAction(
                  host.context.l10n.setPassword,
                  AppIcons.rectangleEllipsis,
                  () =>
                      host.widget.onAction('users', 'account_password', {'account': a['id'], '_name': displayName(a)}),
                ),
                RowAction(host.context.l10n.walletActivity, AppIcons.receiptText, () => showUser(host, a, tab: 2)),
                RowAction(
                  host.context.l10n.deleteAccount,
                  AppIcons.trash2,
                  () => host.widget.onAction('users', 'account_delete', {'account': a['id'], '_name': displayName(a)}),
                  danger: true,
                ),
              ]),
            ],
        ],
      ),
      SizedBox(height: host.context.space(10)),
      ConsoleText(host.context.l10n.ofUsers(rows.length, accounts.length), style: host.muted()),
    ],
  );
}

void editUser(AdminPageHostState host, Map<String, dynamic> a) => host.widget.onAction('users', 'account_update', {
  'account': a['id'],
  'handle': a['handle'],
  'email': a['email'],
  'role': a['role'],
  'is_admin': a['is_admin'],
  'status': a['status'],
  'profile': a['profile'] ?? <String, dynamic>{},
});

Widget projectsPage(AdminPageHostState host) {
  final spaces = asJsonMaps(asJsonMap(host.widget.results['spaces.space_list_all'])['spaces']);
  final q = host.search.text.trim().toLowerCase();
  final rows = spaces.where((s) {
    if (host.filter == 'awake' && machineState(s) != 'awake') return false;
    if (host.filter == 'asleep' && machineState(s) == 'awake') return false;
    return q.isEmpty ||
        '${s['name']} ${s['id']} ${s['owner_id']} ${asJsonMap(s['owner'])['handle']}'.toLowerCase().contains(q);
  }).toList();
  rows.sort((a, b) {
    dynamic av;
    dynamic bv;
    if (host.sort == 'title') {
      av = '${a['name'] ?? a['id']}'.toLowerCase();
      bv = '${b['name'] ?? b['id']}'.toLowerCase();
    } else if (host.sort == 'owner') {
      av = '${asJsonMap(a['owner'])['handle'] ?? a['owner_id']}'.toLowerCase();
      bv = '${asJsonMap(b['owner'])['handle'] ?? b['owner_id']}'.toLowerCase();
    } else if (host.sort == 'spend') {
      av = asJsonNum(a['spent'] ?? asJsonMap(a['usage'])['spent']);
      bv = asJsonNum(b['spent'] ?? asJsonMap(b['usage'])['spent']);
    } else {
      av = '${a['created_at'] ?? ''}';
      bv = '${b['created_at'] ?? ''}';
    }
    final order = Comparable.compare(av as Comparable, bv as Comparable);
    return host.ascending ? order : -order;
  });
  final awake = spaces.where((s) => machineState(s) == 'awake').length;
  final totalSpend = spaces.fold<double>(0, (sum, s) => sum + asJsonNum(s['spent'] ?? asJsonMap(s['usage'])['spent']));
  final palette = chartPalette(host.context);
  // Expo never calls spaces.admins_space_*; no admins-space card.
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.computers,
          subtitle: host.context.l10n.awakeComputersAreBilledByThe,
          child: DonutPanel(
            size: 132,
            center: '${spaces.length}',
            caption: 'projects',
            slices: [
              ChartSlice(host.context.l10n.awake, awake.toDouble(), AppColors.successOf(host.context)),
              ChartSlice(host.context.l10n.asleepOrNone, (spaces.length - awake).toDouble(), palette.first),
            ],
          ),
        ),
        ConsoleSection(
          title: host.context.l10n.topSpenders,
          subtitle: host.context.l10n.totalAcrossProjects(credits(totalSpend)),
          child: BarList(
            maxItems: 4,
            empty: host.context.l10n.noProjectHasSpentAnythingYet,
            items: [
              for (final s in spaces)
                ChartSlice(
                  '${s['name'] ?? s['id']}',
                  asJsonNum(s['spent'] ?? asJsonMap(s['usage'])['spent']),
                  palette[1],
                  display: credits(s['spent'] ?? asJsonMap(s['usage'])['spent']),
                ),
            ],
          ),
        ),
      ],
    ),
    children: [
      host.searchBar(
        host.context.l10n.searchTitleIdOrOwnerHandle,
        trailing: AppPopupMenuButton<String>(
          tooltip: host.context.l10n.sortProjects,
          icon: const Icon(AppIcons.arrowUpDown),
          onSelected: (value) => host.update(() {
            if (host.sort == value) {
              host.ascending = !host.ascending;
            } else {
              host.sort = value;
              host.ascending = value == 'title' || value == 'owner';
            }
          }),
          itemBuilder: (_) => [
            for (final (value, label, icon) in const [
              ('created', 'Newest first', AppIcons.clock),
              ('spend', 'Most spent', AppIcons.banknote),
              ('title', 'Title', AppIcons.arrowDownAZ),
              ('owner', 'Owner', AppIcons.person),
            ])
              CheckedPopupMenuItem(
                value: value,
                checked: host.sort == value,
                child: Row(
                  children: [
                    Icon(icon, size: host.context.iconSize(18)),
                    SizedBox(width: host.context.space(10)),
                    ConsoleText(label),
                  ],
                ),
              ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.allProjects, count: spaces.length),
          ConsoleFilter('awake', host.context.l10n.awake, count: awake, icon: AppIcons.zap),
          ConsoleFilter('asleep', host.context.l10n.asleep, count: spaces.length - awake, icon: AppIcons.moon),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: spaces.isEmpty ? host.context.l10n.noProjectsCreatedYet : host.context.l10n.noProjectsMatch,
        onRowTap: (index) => showProject(host, rows[index]),
        columns: [
          ConsoleColumn(host.context.l10n.project, width: 260),
          ConsoleColumn(host.context.l10n.owner, width: 160),
          ConsoleColumn(host.context.l10n.agents, width: 90, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.machine, width: 120),
          ConsoleColumn(host.context.l10n.spend, width: 120, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.created, width: 150),
        ],
        rows: [
          for (final s in rows)
            [
              Row(
                children: [
                  AppAvatar(
                    '${s['name'] ?? s['id']}',
                    size: 34,
                    avatar: avatarOf(s),
                    icon: s['home'] == true ? AppIcons.house : AppIcons.folder,
                  ),
                  SizedBox(width: host.context.space(10)),
                  Expanded(
                    child: primaryCell(
                      '${s['name'] ?? s['id']}',
                      '${s['home'] == true ? 'Home · ' : ''}${shortId(s['id'])}',
                    ),
                  ),
                ],
              ),
              ConsoleText(owner(s)),
              ConsoleText('${s['agents'] ?? asJsonList(s['workers']).length}', textAlign: TextAlign.end),
              ConsoleStatus(machineState(s)),
              ConsoleText(credits(s['spent'] ?? asJsonMap(s['usage'])['spent']), textAlign: TextAlign.end),
              ConsoleText(adminDate(s['created_at'])),
            ],
        ],
      ),
      SizedBox(height: host.context.space(10)),
      ConsoleText(host.context.l10n.projectsTapARowForOverview(rows.length), style: host.muted()),
    ],
  );
}

void _open(AdminPageHostState host, Widget page) =>
    unawaited(Navigator.of(host.context).push(MaterialPageRoute<void>(builder: (_) => page)));

void showProject(AdminPageHostState host, Map<String, dynamic> project) {
  _open(host, ProjectPage(project: project, onAction: host.widget.onAction));
}

void showUser(AdminPageHostState host, Map<String, dynamic> account, {int tab = 0}) {
  _open(
    host,
    UserPage(account: account, initialTab: tab, onAction: host.widget.onAction, onEdit: () => editUser(host, account)),
  );
}
