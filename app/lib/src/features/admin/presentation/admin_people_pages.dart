import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_project_dialog.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_user_dialog.dart';
import 'admin_widgets.dart';
import '../../../shared/widgets/avatar.dart';

Widget overviewPage(AdminPageHostState host) {
  final scheme = Theme.of(host.context).colorScheme;
  final stats = asJsonMap(host.widget.results['admin.stats']);
  final counters = asJsonMap(stats['counters']).isNotEmpty
      ? asJsonMap(stats['counters'])
      : stats;
  final health = asJsonMap(host.widget.results['admin.health']);
  final counts = asJsonMap(health['counts']);
  final runs = asJsonMaps(
    asJsonMap(host.widget.results['admin.runs_list'])['runs'],
  );
  final payouts = asJsonMaps(
    asJsonMap(host.widget.results['finance.payouts_list'])['payouts'] ??
        asJsonMap(host.widget.results['finance.payouts_list'])['requests'],
  );
  final listings = asJsonMaps(
    asJsonMap(host.widget.results['market.catalog'])['listings'],
  );
  final resources = asJsonMap(
    asJsonMap(host.widget.results['admin.node_stats'])['resources'],
  );
  final pendingPayouts = payouts
      .where((p) => '${p['status']}' == 'pending')
      .toList();
  final pendingListings = listings
      .where((l) => '${l['status']}' == 'pending')
      .length;
  final fail = integer(counts['fail']);
  final warn = integer(counts['warn']);
  final ok = integer(counts['ok']);
  final runTones = <AdminTone, int>{};
  for (final r in runs) {
    final tone = adminTone('${r['status']}');
    runTones[tone] = (runTones[tone] ?? 0) + 1;
  }
  final failedRuns = runTones[AdminTone.bad] ?? 0;
  final needs = <({String text, String target, Color tone, IconData icon})>[
    if (fail > 0)
      (
        text:
            '$fail deploy ${fail == 1 ? 'check needs' : 'checks need'} fixing',
        target: 'Health',
        tone: AppColors.dangerOf(host.context),
        icon: AppIcons.shieldAlert,
      ),
    if (pendingPayouts.isNotEmpty)
      (
        text:
            '${pendingPayouts.length} payout ${pendingPayouts.length == 1 ? 'request' : 'requests'} · ${money(sumOf(pendingPayouts, 'amount'))}',
        target: 'Finance · Payouts',
        tone: AppColors.warningOf(host.context),
        icon: AppIcons.banknote,
      ),
    if (pendingListings > 0)
      (
        text:
            '$pendingListings marketplace ${pendingListings == 1 ? 'listing waits' : 'listings wait'} for review',
        target: 'Agents',
        tone: AppColors.warningOf(host.context),
        icon: AppIcons.messageSquareText,
      ),
    if (failedRuns > 0)
      (
        text:
            '$failedRuns agent ${failedRuns == 1 ? 'run' : 'runs'} failed recently',
        target: 'Projects',
        tone: AppColors.dangerOf(host.context),
        icon: AppIcons.circleAlert,
      ),
    if (warn > 0)
      (
        text:
            '$warn deployment ${warn == 1 ? 'check is' : 'checks are'} worth a look',
        target: 'Health',
        tone: AppColors.warningOf(host.context),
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
      AdminHeroCard(
        icon: needs.isEmpty ? AppIcons.badgeCheck : AppIcons.bellRing,
        title: needs.isEmpty
            ? host.context.l10n.allClear
            : '${needs.length} ${needs.length == 1 ? 'thing needs' : 'things need'} you',
        message: needs.isEmpty
            ? host.context.l10n.noReviewsPayoutsOrFailingChecks
            : host.context.l10n.startWithTheMostUrgentBelow,
        visual: AdminGauge(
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
        AdminSectionCard(
          title: host.context.l10n.needsYou,
          icon: AppIcons.inbox,
          padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 10)),
          child: Column(
            children: [
              for (final item in needs)
                ListTile(
                  shape: host.context.style.shape(
                    AppShape.controlOf(host.context),
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: ShapeDecoration(
                      color: item.tone.withValues(alpha: .16),
                      shape: host.context.style.shape(host.context.corner(16)),
                    ),
                    child: Icon(
                      item.icon,
                      color: item.tone,
                      size: host.context.iconSize(21),
                    ),
                  ),
                  title: AdminText(
                    item.text,
                    style: TextStyle(fontWeight: host.context.weight(700)),
                  ),
                  subtitle: AdminText(item.target),
                  trailing: const Icon(AppIcons.chevronForward),
                  onTap: () => host.widget.onNavigate(item.target),
                ),
            ],
          ),
        ),
      ],
      SizedBox(height: host.context.space(22)),
      host.heading(host.context.l10n.platform),
      AdminGrid(
        children: [
          AdminStatCard(
            label: host.context.l10n.users,
            value: compact(counters['users'] ?? counters['accounts']),
            hint: host.context.l10n.accountsAndWallets,
            icon: AppIcons.people,
            onTap: () => host.widget.onNavigate(host.context.l10n.users),
          ),
          AdminStatCard(
            label: host.context.l10n.projects2,
            value: compact(counters['projects'] ?? counters['spaces']),
            hint: host.context.l10n.workspacesAndMachines,
            icon: AppIcons.folder,
            tone: AppColors.cyanOf(host.context),
            onTap: () => host.widget.onNavigate(host.context.l10n.projects2),
          ),
          AdminStatCard(
            label: host.context.l10n.bots,
            value: compact(counters['bots']),
            hint: host.context.l10n.agentsAndApps,
            icon: AppIcons.bot,
            tone: AppColors.successOf(host.context),
            onTap: () => host.widget.onNavigate(host.context.l10n.agents),
          ),
          AdminStatCard(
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
      AdminGrid(
        maxColumns: 3,
        minTileWidth: 300,
        children: [
          AdminSectionCard(
            title: host.context.l10n.deploymentChecks,
            icon: AppIcons.activity,
            trailing: TextButton(
              onPressed: () => host.widget.onNavigate(host.context.l10n.health),
              child: AdminText(host.context.l10n.open),
            ),
            child: AdminDonutPanel(
              size: 132,
              center: '$checks',
              caption: 'checks',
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
          AdminSectionCard(
            title: host.context.l10n.recentAgentRuns,
            icon: AppIcons.circlePlay,
            child: AdminDonutPanel(
              size: 132,
              center: '${runs.length}',
              caption: 'runs',
              emptyLabel: host.context.l10n.noRunsYet,
              slices: [
                AdminChartSlice(
                  host.context.l10n.finished,
                  (runTones[AdminTone.ok] ?? 0).toDouble(),
                  AppColors.successOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.inProgress,
                  (runTones[AdminTone.warn] ?? 0).toDouble(),
                  AppColors.cyanOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.failed,
                  failedRuns.toDouble(),
                  AppColors.dangerOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.other,
                  (runTones[AdminTone.neutral] ?? 0).toDouble(),
                  scheme.outline,
                ),
              ],
            ),
          ),
          AdminSectionCard(
            title: host.context.l10n.thisNode,
            icon: AppIcons.server,
            trailing: TextButton(
              onPressed: () =>
                  host.widget.onNavigate(host.context.l10n.nodeHost),
              child: AdminText(host.context.l10n.live2),
            ),
            child: resources.isEmpty
                ? AdminText(
                    host.context.l10n.noHostReadingYet,
                    style: host.muted(),
                  )
                : Wrap(
                    alignment: WrapAlignment.spaceAround,
                    spacing: host.context.space(8),
                    runSpacing: host.context.space(8),
                    children: [
                      AdminGauge(
                        size: 96,
                        thickness: 10,
                        label: 'CPU',
                        value:
                            (load.isEmpty ? 0 : load.first) /
                            (cores == 0 ? 1 : cores),
                      ),
                      AdminGauge(
                        size: 96,
                        thickness: 10,
                        label: host.context.l10n.memory,
                        value: asJsonNum(resources['mem_used_percent']) / 100,
                      ),
                      AdminGauge(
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
  final accounts = asJsonMaps(
    asJsonMap(host.widget.results['users.accounts_list'])['accounts'],
  );
  final admins = asJsonMaps(
    asJsonMap(host.widget.results['admin.admins_list'])['admins'],
  );
  final adminIds = admins.map((a) => '${a['id']}').toSet();
  bool isAdmin(Map<String, dynamic> a) =>
      a['is_admin'] == true ||
      '${a['role']}' == 'admin' ||
      adminIds.contains('${a['id']}');
  String status(Map<String, dynamic> a) =>
      '${a['status'] ?? 'active'}'.toLowerCase();
  final q = host.search.text.trim().toLowerCase();
  final rows = accounts.where((a) {
    if (host.filter == 'admin' && !isAdmin(a)) return false;
    if (host.filter != 'all' &&
        host.filter != 'admin' &&
        host.filter != status(a)) {
      return false;
    }
    return q.isEmpty ||
        '${a['handle']} ${a['email']} ${a['id']} ${jsonEncode(a['profile'] ?? {})}'
            .toLowerCase()
            .contains(q);
  }).toList();
  final active = accounts.where((a) => status(a) == 'active').length;
  final disabled = accounts.where((a) => status(a) == 'disabled').length;
  final pending = accounts.where((a) => status(a) == 'pending').length;
  final adminCount = accounts.where(isAdmin).length;
  final palette = adminPalette(host.context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 2,
        minTileWidth: 340,
        children: [
          AdminSectionCard(
            title: host.context.l10n.accounts,
            icon: AppIcons.people,
            child: AdminDonutPanel(
              size: 132,
              center: '${accounts.length}',
              caption: 'accounts',
              slices: [
                AdminChartSlice(
                  host.context.l10n.active,
                  active.toDouble(),
                  AppColors.successOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.pending,
                  pending.toDouble(),
                  AppColors.warningOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.disabled,
                  disabled.toDouble(),
                  AppColors.dangerOf(host.context),
                ),
              ],
            ),
          ),
          AdminSectionCard(
            title: host.context.l10n.largestWallets,
            icon: AppIcons.wallet,
            child: AdminBarList(
              maxItems: 4,
              empty: host.context.l10n.noWalletHoldsCreditsYet,
              items: [
                for (var i = 0; i < accounts.length; i++)
                  AdminChartSlice(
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
      SizedBox(height: host.context.space(18)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.searchNameHandleEmailOrUser,
        onChanged: (_) => host.update(() {}),
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption(
            'all',
            host.context.l10n.everyone,
            count: accounts.length,
          ),
          AdminFilterOption(
            'active',
            host.context.l10n.active,
            count: active,
            icon: AppIcons.circleCheck,
          ),
          if (pending > 0)
            AdminFilterOption(
              'pending',
              host.context.l10n.pending,
              count: pending,
              icon: AppIcons.hourglass,
            ),
          AdminFilterOption(
            'disabled',
            host.context.l10n.blocked,
            count: disabled,
            icon: AppIcons.blocked,
          ),
          AdminFilterOption(
            'admin',
            host.context.l10n.admins,
            count: adminCount,
            icon: AppIcons.shield,
          ),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      AdminDataTable(
        empty: q.isEmpty
            ? host.context.l10n.noAccountsRegisteredYet
            : host.context.l10n.noUsersMatch,
        onRowTap: (index) => showUser(host, rows[index]),
        columns: [
          AdminTableColumn(host.context.l10n.user, width: 220),
          AdminTableColumn(host.context.l10n.email, width: 210),
          AdminTableColumn(host.context.l10n.role, width: 100),
          AdminTableColumn(host.context.l10n.status, width: 110),
          AdminTableColumn(
            host.context.l10n.balance,
            width: 110,
            align: TextAlign.end,
          ),
          AdminTableColumn(host.context.l10n.lastSeen2, width: 130),
          // Three 48 px icon buttons plus cell padding, on one line.
          AdminTableColumn(
            host.context.l10n.actions,
            width: 172,
            align: TextAlign.end,
          ),
        ],
        rows: [
          for (final a in rows)
            [
              host.personCell(
                displayName(a),
                '@${a['handle'] ?? 'unknown'}',
                avatar: avatarOf(a),
              ),
              AdminText('${a['email'] ?? '—'}'),
              isAdmin(a)
                  ? const RoleBadge(admin: true)
                  : const RoleBadge(admin: false),
              AdminStatusPill(status(a)),
              AdminText(credits(a['balance']), textAlign: TextAlign.end),
              AdminText(adminDate(a['last_seen'] ?? a['created_at'])),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: host.context.space(3),
                children: [
                  IconButton(
                    tooltip: host.context.l10n.editProfileAndAccess,
                    onPressed: () => editUser(host, a),
                    icon: Icon(
                      AppIcons.pencil,
                      size: host.context.iconSize(18),
                    ),
                  ),
                  IconButton(
                    tooltip: host.context.l10n.grantCredits,
                    onPressed: () => host.widget.onAction(
                      'finance',
                      'wallet_mint',
                      {'target': a['id'], '_name': displayName(a)},
                    ),
                    icon: Icon(
                      AppIcons.creditCard,
                      size: host.context.iconSize(18),
                    ),
                  ),
                  AppPopupMenuButton<String>(
                    tooltip: host.context.l10n.moreActions,
                    onSelected: (value) {
                      if (value == 'password') {
                        host.widget.onAction('users', 'account_password', {
                          'account': a['id'],
                          '_name': displayName(a),
                        });
                      } else if (value == 'ledger') {
                        showUser(host, a, tab: 2);
                      } else {
                        host.widget.onAction('users', 'account_delete', {
                          'account': a['id'],
                          '_name': displayName(a),
                        });
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'password',
                        child: ListTile(
                          leading: const Icon(AppIcons.rectangleEllipsis),
                          title: AdminText(host.context.l10n.setPassword),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'ledger',
                        child: ListTile(
                          leading: const Icon(AppIcons.receiptText),
                          title: AdminText(host.context.l10n.walletActivity),
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: const Icon(AppIcons.trash2),
                          title: AdminText(host.context.l10n.deleteAccount),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
        ],
      ),
      SizedBox(height: host.context.space(10)),
      AdminText(
        host.context.l10n.ofUsers(rows.length, accounts.length),
        style: host.muted(),
      ),
    ],
  );
}

void editUser(AdminPageHostState host, Map<String, dynamic> a) =>
    host.widget.onAction('users', 'account_update', {
      'account': a['id'],
      'handle': a['handle'],
      'email': a['email'],
      'role': a['role'],
      'is_admin': a['is_admin'],
      'status': a['status'],
      'profile': a['profile'] ?? <String, dynamic>{},
    });

Widget projectsPage(AdminPageHostState host) {
  final spaces = asJsonMaps(
    asJsonMap(host.widget.results['spaces.space_list_all'])['spaces'],
  );
  final q = host.search.text.trim().toLowerCase();
  final rows = spaces.where((s) {
    if (host.filter == 'awake' && machineState(s) != 'awake') return false;
    if (host.filter == 'asleep' && machineState(s) == 'awake') return false;
    return q.isEmpty ||
        '${s['name']} ${s['id']} ${s['owner_id']} ${asJsonMap(s['owner'])['handle']}'
            .toLowerCase()
            .contains(q);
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
  final totalSpend = spaces.fold<double>(
    0,
    (sum, s) => sum + asJsonNum(s['spent'] ?? asJsonMap(s['usage'])['spent']),
  );
  final palette = adminPalette(host.context);
  // Expo never calls spaces.admins_space_*; no admins-space card.
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 2,
        minTileWidth: 340,
        children: [
          AdminSectionCard(
            title: host.context.l10n.computers,
            icon: AppIcons.monitor,
            subtitle: host.context.l10n.awakeComputersAreBilledByThe,
            child: AdminDonutPanel(
              size: 132,
              center: '${spaces.length}',
              caption: 'projects',
              slices: [
                AdminChartSlice(
                  host.context.l10n.awake,
                  awake.toDouble(),
                  AppColors.successOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.asleepOrNone,
                  (spaces.length - awake).toDouble(),
                  palette.first,
                ),
              ],
            ),
          ),
          AdminSectionCard(
            title: host.context.l10n.topSpenders,
            icon: AppIcons.trendingUp,
            subtitle: host.context.l10n.totalAcrossProjects(
              credits(totalSpend),
            ),
            child: AdminBarList(
              maxItems: 4,
              empty: host.context.l10n.noProjectHasSpentAnythingYet,
              items: [
                for (final s in spaces)
                  AdminChartSlice(
                    '${s['name'] ?? s['id']}',
                    asJsonNum(s['spent'] ?? asJsonMap(s['usage'])['spent']),
                    palette[1],
                    display: credits(
                      s['spent'] ?? asJsonMap(s['usage'])['spent'],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.searchTitleIdOrOwnerHandle,
        onChanged: (_) => host.update(() {}),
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
                    AdminText(label),
                  ],
                ),
              ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption(
            'all',
            host.context.l10n.allProjects,
            count: spaces.length,
          ),
          AdminFilterOption(
            'awake',
            host.context.l10n.awake,
            count: awake,
            icon: AppIcons.zap,
          ),
          AdminFilterOption(
            'asleep',
            host.context.l10n.asleep,
            count: spaces.length - awake,
            icon: AppIcons.moon,
          ),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      AdminDataTable(
        empty: spaces.isEmpty
            ? host.context.l10n.noProjectsCreatedYet
            : host.context.l10n.noProjectsMatch,
        onRowTap: (index) => showProject(host, rows[index]),
        columns: [
          AdminTableColumn(host.context.l10n.project, width: 260),
          AdminTableColumn(host.context.l10n.owner, width: 160),
          AdminTableColumn(
            host.context.l10n.agents,
            width: 90,
            align: TextAlign.end,
          ),
          AdminTableColumn(host.context.l10n.machine, width: 120),
          AdminTableColumn(
            host.context.l10n.spend,
            width: 120,
            align: TextAlign.end,
          ),
          AdminTableColumn(host.context.l10n.created, width: 150),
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
              AdminText(owner(s)),
              AdminText(
                '${s['agents'] ?? asJsonList(s['workers']).length}',
                textAlign: TextAlign.end,
              ),
              AdminStatusPill(machineState(s)),
              AdminText(
                credits(s['spent'] ?? asJsonMap(s['usage'])['spent']),
                textAlign: TextAlign.end,
              ),
              AdminText(adminDate(s['created_at'])),
            ],
        ],
      ),
      SizedBox(height: host.context.space(10)),
      AdminText(
        host.context.l10n.projectsTapARowForOverview(rows.length),
        style: host.muted(),
      ),
    ],
  );
}

void showProject(AdminPageHostState host, Map<String, dynamic> project) {
  final id = '${project['id'] ?? project['space_id'] ?? ''}';
  showAppDialog<void>(
    context: host.context,
    builder: (context) => ProjectDialog(
      project: project,
      onAction: host.widget.onAction,
      loadDetail: () => host.widget.onDirectAction('spaces', 'space_detail', {
        'space': id,
        'admin': true,
      }),
      loadWork: () => host.widget.onDirectAction('spaces', 'admin_work_log', {
        'space': id,
        'limit': 200,
      }),
      loadFiles: () =>
          host.widget.onDirectAction('spaces', 'admin_files', {'space': id}),
    ),
  );
}

void showUser(
  AdminPageHostState host,
  Map<String, dynamic> account, {
  int tab = 0,
}) {
  showAppDialog<void>(
    context: host.context,
    builder: (context) => UserDialog(
      account: account,
      initialTab: tab,
      onAction: host.widget.onAction,
      onEdit: () => editUser(host, account),
      loadFinance: () => host.widget.onDirectAction(
        'finance',
        'admin_account',
        {'account': account['id'], 'limit': 200},
      ),
    ),
  );
}
