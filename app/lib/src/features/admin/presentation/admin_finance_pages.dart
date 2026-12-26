import 'dart:async';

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
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

void buildSetPeriod(AdminPageContentState state, String value) {
    state.update(() => state.filter = value);
    final days = const {'7d': 7, '30d': 30, '90d': 90}[value];
    state.widget.onQuery?.call('finance.overview', {
      if (days != null)
        'since': DateTime.now()
            .toUtc()
            .subtract(Duration(days: days))
            .toIso8601String(),
    });
  }

Widget buildFinancePage(AdminPageContentState state) {
    final o = asJsonMap(state.widget.results['finance.overview']);
    final income = asJsonMap(o['income']);
    final charged = asJsonMap(o['charged']);
    final paid = asJsonMap(o['paid_out']);
    final reconcile = asJsonMap(state.widget.results['finance.reconcile']);
    final costs = asJsonMap(state.widget.results['finance.costs']);
    final providers = asJsonMap(state.widget.results['finance.provider_costs']);
    final palette = adminPalette(state.context);
    final components = [
      AdminChartSlice(
        state.context.l10n.llmTokens,
        asJsonNum(charged['llm']),
        palette[0],
        display: money(charged['llm']),
      ),
      AdminChartSlice(
        state.context.l10n.computers,
        asJsonNum(charged['compute']),
        palette[1],
        display: money(charged['compute']),
      ),
      AdminChartSlice(
        state.context.l10n.agentTime,
        asJsonNum(charged['agent_time']),
        palette[2],
        display: money(charged['agent_time']),
      ),
      AdminChartSlice(
        state.context.l10n.apps,
        asJsonNum(charged['tools']),
        palette[3],
        display: money(charged['tools']),
      ),
    ];
    final destinations = [
      AdminChartSlice(
        state.context.l10n.creators,
        asJsonNum(paid['creators']),
        palette[4],
        display: money(paid['creators']),
      ),
      AdminChartSlice(
        state.context.l10n.platform,
        asJsonNum(o['kept']),
        AppColors.successOf(state.context),
        display: money(o['kept']),
      ),
    ];
    final bill = asJsonNum(
      providers['bill'] ?? providers['total'] ?? costs['compute'],
    );
    final billed = asJsonNum(providers['charged'] ?? charged['compute']);
    final issues = asJsonMaps(reconcile['issues']);
    final balanced = reconcile['ok'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminFilterChips<String>(
          selected:
              state.filter == 'all' || const {'7d', '30d', '90d'}.contains(state.filter)
              ? state.filter
              : 'all',
          onSelected: state.setPeriod,
          options: [
            AdminFilterOption(
              '7d',
              state.context.l10n.last7Days,
              icon: AppIcons.calendar,
            ),
            AdminFilterOption('30d', state.context.l10n.last30Days),
            AdminFilterOption('90d', state.context.l10n.last90Days),
            AdminFilterOption(
              'all',
              state.context.l10n.allTime,
              icon: AppIcons.infinity,
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminGrid(
          children: [
            AdminStatCard(
              label: state.context.l10n.income,
              value: money(income['credits_sold']),
              hint:
                  state.context.l10n.creditPacksSoldPurchases(integer(income['purchases'])),
              icon: AppIcons.arrowDownLeft,
              tone: AppColors.successOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.customerSpend,
              value: money(charged['total']),
              hint: state.context.l10n.usedOnWork(credits(charged['total'])),
              icon: AppIcons.chartLine,
            ),
            AdminStatCard(
              label: state.context.l10n.paidToCreators,
              value: money(paid['creators']),
              hint: state.context.l10n.earnedByPeopleSAgentsAnd,
              icon: AppIcons.people,
              tone: palette[4],
            ),
            AdminStatCard(
              label: state.context.l10n.netRevenue,
              value: money(o['kept']),
              hint: state.context.l10n.keptByThePlatformBeforeProvider,
              icon: AppIcons.landmark,
              progress: asJsonNum(charged['total']) <= 0
                  ? null
                  : asJsonNum(o['kept']) / asJsonNum(charged['total']),
              tone: asJsonNum(o['kept']) < 0
                  ? AppColors.dangerOf(state.context)
                  : AppColors.successOf(state.context),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 360,
          children: [
            AdminSectionCard(
              title: state.context.l10n.whatCustomersSpentItOn,
              icon: AppIcons.chartPie,
              child: AdminDonutPanel(
                center: money(charged['total']),
                caption: 'spent',
                slices: components,
              ),
            ),
            AdminSectionCard(
              title: state.context.l10n.whereItEndedUp,
              icon: AppIcons.split,
              child: Column(
                children: [
                  AdminStackedBar(slices: destinations, height: 22),
                  SizedBox(height: state.context.space(14)),
                  AdminKeyValue(state.context.l10n.platformLlm, money(paid['platform_llm'])),
                  AdminKeyValue(
                    state.context.l10n.platformCompute,
                    money(paid['platform_compute']),
                  ),
                  AdminKeyValue(state.context.l10n.platformBots, money(paid['platform_bots'])),
                  const Divider(height: 22),
                  AdminKeyValue(
                    state.context.l10n.unspentCreditsUsersHold,
                    money(o['held_by_users']),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.computersProviderBillVsWhatYou,
          icon: AppIcons.arrowLeftRight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final margin = billed <= 0 ? 0.0 : (billed - bill) / billed;
              final bars = Column(
                children: [
                  AdminBarList(
                    items: [
                      AdminChartSlice(
                        context.l10n.customersCharged,
                        billed,
                        AppColors.successOf(context),
                        display: money(billed),
                      ),
                      AdminChartSlice(
                        context.l10n.providerBilled,
                        bill,
                        AppColors.warningOf(context),
                        display: money(bill),
                      ),
                    ],
                  ),
                  for (final row in asJsonMaps(providers['by_resource']))
                    AdminKeyValue(
                      '${row['label'] ?? row['resource']}',
                      money(row['units'] ?? row['cost']),
                    ),
                ],
              );
              final gauge = AdminGauge(
                value: margin.clamp(0, 1).toDouble(),
                label: 'margin',
                display: billed <= 0 ? '—' : '${(margin * 100).round()}%',
                color: margin < 0 ? AppColors.dangerOf(context) : AppColors.successOf(context),
                size: 124,
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  children: [gauge, SizedBox(height: context.space(12)), bars],
                );
              }
              return Row(
                children: [
                  gauge,
                  SizedBox(width: context.space(24)),
                  Expanded(child: bars),
                ],
              );
            },
          ),
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.ledgerCheck,
          icon: balanced ? AppIcons.badgeCheck : AppIcons.circleAlert,
          trailing: IconButton.filledTonal(
            tooltip: state.context.l10n.reconcileWallets,
            onPressed: state.widget.onRefresh,
            icon: Icon(AppIcons.refreshCw, size: state.context.iconSize(19)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AdminStatusPill(balanced ? 'healthy' : 'error'),
                  SizedBox(width: state.context.space(10)),
                  Expanded(
                    child: AdminText(
                      balanced
                          ? state.context.l10n.balancedWalletsChecked(integer(reconcile['checked']))
                          : state.context.l10n.reconciliationInWallets(issues.length, appL10n.data(issues.length == 1 ? 'issue' : 'issues'), integer(reconcile['checked'])),
                    ),
                  ),
                ],
              ),
              for (final issue in issues)
                Container(
                  margin: state.context.insets(const EdgeInsets.only(top: 10)),
                  padding: state.context.insets(const EdgeInsets.all(12)),
                  decoration: BoxDecoration(
                    color: AppColors.dangerOf(state.context).withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.warning,
                        color: AppColors.dangerOf(state.context),
                        size: state.context.iconSize(20),
                      ),
                      SizedBox(width: state.context.space(10)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AdminText(
                              '${issue['kind']}'.replaceAll('_', ' '),
                              style: TextStyle(
                                fontWeight: state.context.weight(700),
                              ),
                            ),
                            SelectableText(
                              '${issue['detail'] ?? ''} · ${issue['account_id'] ?? ''}',
                              style: state.muted(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

Widget buildPurchasesPage(AdminPageContentState state) {
    final response = asJsonMap(state.widget.results['finance.purchases_list']);
    final all = asJsonMaps(response['purchases'] ?? response['transactions']);
    final q = state.search.text.trim().toLowerCase();
    final charged = all
        .where((p) => '${p['status']}' == 'credited' && p['sandbox'] != true)
        .toList();
    final sandbox = all.where((p) => p['sandbox'] == true).toList();
    final pending = all.where((p) => '${p['status']}' == 'pending').toList();
    final reversed = all.where((p) => '${p['status']}' == 'reversed').toList();
    final rows = all.where((p) {
      final match = switch (state.filter) {
        'live' => '${p['status']}' == 'credited' && p['sandbox'] != true,
        'sandbox' => p['sandbox'] == true,
        'pending' => '${p['status']}' == 'pending',
        'reversed' => '${p['status']}' == 'reversed',
        _ => true,
      };
      return match &&
          (q.isEmpty ||
              '${p['email']} ${p['product_id']} ${p['status']} ${p['transaction_id']} ${p['id']}'
                  .toLowerCase()
                  .contains(q));
    }).toList();
    final selectedRows = all
        .where((p) => state.selected.contains(rowId(p)))
        .toList();
    final selectedSandbox = selectedRows
        .where((p) => p['sandbox'] == true)
        .length;
    final selectedLive = selectedRows.length - selectedSandbox;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          children: [
            AdminStatCard(
              label: state.context.l10n.charged,
              value: money(sumOf(charged, 'amount')),
              hint: state.context.l10n.livePurchases(charged.length),
              icon: AppIcons.circleDollarSign,
              tone: AppColors.successOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.sandbox,
              value: money(sumOf(sandbox, 'amount')),
              hint: state.context.l10n.testTransactions(sandbox.length),
              icon: AppIcons.flaskConical,
              tone: AppColors.cyanOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.pending,
              value: money(sumOf(pending, 'amount')),
              hint: '${pending.length} waiting',
              icon: AppIcons.hourglass,
              tone: pending.isEmpty ? null : AppColors.warningOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.reversed,
              value: money(sumOf(reversed, 'amount')),
              hint: '${reversed.length} refunds',
              icon: AppIcons.undo2,
              tone: reversed.isEmpty ? null : AppColors.dangerOf(state.context),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.purchasesByOutcome,
          icon: AppIcons.chartColumnStacked,
          child: AdminStackedBar(
            height: 20,
            slices: [
              AdminChartSlice(
                state.context.l10n.live2,
                charged.length.toDouble(),
                AppColors.successOf(state.context),
              ),
              AdminChartSlice(
                state.context.l10n.sandbox,
                sandbox.length.toDouble(),
                AppColors.cyanOf(state.context),
              ),
              AdminChartSlice(
                state.context.l10n.pending,
                pending.length.toDouble(),
                AppColors.warningOf(state.context),
              ),
              AdminChartSlice(
                state.context.l10n.reversed,
                reversed.length.toDouble(),
                AppColors.dangerOf(state.context),
              ),
            ],
          ),
        ),
        SizedBox(height: state.context.space(18)),
        AdminSearchField(
          controller: state.search,
          hint: state.context.l10n.searchEmailProductOrStatus,
          onChanged: (_) => state.update(() {}),
        ),
        SizedBox(height: state.context.space(12)),
        AdminFilterChips<String>(
          selected: state.filter,
          onSelected: (v) => state.update(() => state.filter = v),
          options: [
            AdminFilterOption('all', state.context.l10n.all, count: all.length),
            AdminFilterOption('live', state.context.l10n.live2, count: charged.length),
            AdminFilterOption('sandbox', state.context.l10n.sandbox, count: sandbox.length),
            AdminFilterOption('pending', state.context.l10n.pending, count: pending.length),
            AdminFilterOption('reversed', state.context.l10n.reversed, count: reversed.length),
          ],
        ),
        AnimatedSize(
          duration: state.context.motion(220),
          curve: state.context.motionCurve,
          child: state.selected.isEmpty
              ? const SizedBox(width: double.infinity)
              : Container(
                  margin: state.context.insets(const EdgeInsets.only(top: 12)),
                  padding: state.context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8)),
                  decoration: BoxDecoration(
                    color: ThemeRoles.selectedFill(state.context),
                    borderRadius: state.context.corners(999),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.listChecks,
                        color: ThemeRoles.selectedInk(state.context),
                      ),
                      SizedBox(width: state.context.space(10)),
                      Expanded(
                        child: AdminText(
                          '${state.selected.length} selected',
                          style: TextStyle(
                            fontWeight: state.context.weight(700),
                            color: ThemeRoles.selectedInk(state.context),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => state.update(state.selected.clear),
                        child: AdminText(state.context.l10n.clear),
                      ),
                      if (selectedLive > 0)
                        OutlinedButton(
                          onPressed: () => state.labelPurchases(selectedRows, true),
                          child: AdminText(state.context.l10n.markSandbox(selectedLive)),
                        ),
                      if (selectedLive > 0 && selectedSandbox > 0)
                        SizedBox(width: state.context.space(8)),
                      if (selectedSandbox > 0)
                        FilledButton(
                          onPressed: () => state.labelPurchases(selectedRows, false),
                          child: AdminText(state.context.l10n.markLive(selectedSandbox)),
                        ),
                    ],
                  ),
                ),
        ),
        SizedBox(height: state.context.space(14)),
        AdminDataTable(
          empty: all.isEmpty
              ? state.context.l10n.creditPackSalesWillAppearHere
              : state.context.l10n.noPurchasesMatch,
          selected: (index) => state.selected.contains(rowId(rows[index])),
          onRowTap: (index) => state.update(() {
            final id = rowId(rows[index]);
            state.selected.contains(id) ? state.selected.remove(id) : state.selected.add(id);
          }),
          columns: [
            const AdminTableColumn('', width: 48),
            AdminTableColumn(state.context.l10n.customer, width: 240),
            AdminTableColumn(state.context.l10n.product, width: 180),
            AdminTableColumn(state.context.l10n.amount, width: 110, align: TextAlign.end),
            AdminTableColumn(state.context.l10n.status, width: 170),
            AdminTableColumn(state.context.l10n.purchased, width: 150),
            AdminTableColumn(state.context.l10n.transaction, width: 170),
          ],
          rows: [
            for (final p in rows)
              [
                Checkbox(
                  value: state.selected.contains(rowId(p)),
                  onChanged: (_) => state.update(() {
                    final id = rowId(p);
                    state.selected.contains(id)
                        ? state.selected.remove(id)
                        : state.selected.add(id);
                  }),
                ),
                state.personCell(
                  '${p['email'] ?? p['account_handle'] ?? 'Unknown'}',
                  shortId(p['account_id']),
                ),
                AdminText('${p['product_id'] ?? p['product'] ?? '—'}'),
                AdminText(
                  money(p['amount'] ?? p['listed_amount']),
                  textAlign: TextAlign.end,
                ),
                Wrap(
                  spacing: state.context.space(5),
                  runSpacing: state.context.space(4),
                  children: [
                    AdminStatusPill('${p['status'] ?? 'pending'}'),
                    if (p['sandbox'] == true) const AdminStatusPill('sandbox'),
                  ],
                ),
                AdminText(adminDate(p['created_at'] ?? p['purchased_at'])),
                AdminText(shortId(p['transaction_id'] ?? p['id'])),
              ],
          ],
        ),
      ],
    );
  }

Future<void> buildLabelPurchases(
  AdminPageContentState state,
    List<Map<String, dynamic>> purchases,
    bool sandbox,
  ) async {
    await state.widget.onDirectAction('finance', 'purchases_label', {
      'transaction_ids': purchases
          .map((p) => '${p['transaction_id'] ?? p['id']}')
          .toList(),
      'sandbox': sandbox,
    });
    if (state.mounted) state.update(state.selected.clear);
  }

Widget buildPayoutsPage(AdminPageContentState state) {
    final response = asJsonMap(state.widget.results['finance.payouts_list']);
    final all = asJsonMaps(response['payouts'] ?? response['requests']);
    final pending = all.where((p) => '${p['status']}' == 'pending').toList();
    final paid = all.where((p) => '${p['status']}' == 'paid').toList();
    final rejected = all.where((p) => '${p['status']}' == 'rejected').toList();
    final ordered = [...all]
      ..sort((a, b) {
        // Waiting requests first, then newest.
        final wait = ('${a['status']}' == 'pending' ? 0 : 1).compareTo(
          '${b['status']}' == 'pending' ? 0 : 1,
        );
        return wait != 0
            ? wait
            : '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}');
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 3,
          children: [
            AdminStatCard(
              label: state.context.l10n.waitingToPay,
              value: money(sumOf(pending, 'amount')),
              hint:
                  '${pending.length} ${pending.length == 1 ? 'request' : 'requests'}',
              icon: AppIcons.hourglass,
              tone: pending.isEmpty ? null : AppColors.warningOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.markedPaid,
              value: money(sumOf(paid, 'amount')),
              hint: state.context.l10n.thisQueueOnlyAlreadyResolved,
              icon: AppIcons.badgeDollarSign,
              tone: AppColors.successOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.returned,
              value: money(sumOf(rejected, 'amount')),
              hint: '${rejected.length} rejected',
              icon: AppIcons.undo2,
              tone: rejected.isEmpty ? null : AppColors.dangerOf(state.context),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.queue,
          icon: AppIcons.banknote,
          subtitle:
              state.context.l10n.payCreatorsExternallyThenRecordThe,
          padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
          child: ordered.isEmpty
              ? AdminEmptyState(
                  state.context.l10n.noPayouts,
                  state.context.l10n.creatorWithdrawalRequestsWillAppearHere,
                  icon: AppIcons.banknote,
                )
              : Column(
                  children: [
                    for (final p in ordered)
                      ExpansionTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        collapsedShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppShape.controlOf(state.context)),
                        ),
                        initiallyExpanded:
                            '${p['status']}' == 'pending' &&
                            identical(p, ordered.first),
                        leading: AdminAvatar(
                          '${p['handle'] ?? p['account_id'] ?? '?'}',
                          size: 40,
                        ),
                        title: AdminText(
                          '${(p['handle'] ?? '').toString().isEmpty ? p['account_id'] ?? 'Creator' : '@${p['handle']}'}',
                          style: TextStyle(fontWeight: state.context.weight(700)),
                        ),
                        subtitle: AdminText(
                          '${money(p['amount'])} · ${adminDate(p['created_at'])} · ${p['method'] ?? 'external'}',
                        ),
                        trailing: AdminStatusPill(
                          '${p['status'] ?? 'pending'}',
                        ),
                        childrenPadding: state.context.insets(const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          14,
                        )),
                        children: [
                          for (final e in asJsonMap(p['destination']).entries)
                            AdminKeyValue(
                              humanKey(e.key),
                              '${e.value}',
                              mono: true,
                            ),
                          if (p['destination'] is String)
                            AdminKeyValue(
                              state.context.l10n.destination,
                              '${p['destination']}',
                              mono: true,
                            ),
                          AdminKeyValue(
                            state.context.l10n.requestId,
                            '${p['id'] ?? p['request_id']}',
                            mono: true,
                          ),
                          if ('${p['status']}' == 'pending') ...[
                            SizedBox(height: state.context.space(8)),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: state.context.space(8),
                              runSpacing: state.context.space(8),
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      state.resolvePayout(p, 'rejected'),
                                  icon: Icon(
                                    AppIcons.undo2,
                                    size: state.context.iconSize(18),
                                  ),
                                  label: AdminText(state.context.l10n.rejectAndReturnFunds),
                                ),
                                FilledButton.icon(
                                  onPressed: () => state.resolvePayout(p, 'paid'),
                                  icon: Icon(
                                    AppIcons.badgeDollarSign,
                                    size: state.context.iconSize(18),
                                  ),
                                  label: AdminText(state.context.l10n.markPaid),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }

void buildResolvePayout(AdminPageContentState state, Map<String, dynamic> p, String status) =>
      state.widget.onAction('finance', 'payout_resolve', {
        'payout_id': p['id'],
        'status': status,
        '_amount': p['amount'],
        '_name': p['handle'],
      });
