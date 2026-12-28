import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';

void setPeriod(AdminPageHostState host, String value) {
  host.update(() => host.filter = value);
  final days = const {'7d': 7, '30d': 30, '90d': 90}[value];
  host.widget.onQuery?.call('finance.overview', {
    if (days != null) 'since': DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String(),
  });
}

Widget financePage(AdminPageHostState host) {
  final o = asJsonMap(host.widget.results['finance.overview']);
  final income = asJsonMap(o['income']);
  final charged = asJsonMap(o['charged']);
  final paid = asJsonMap(o['paid_out']);
  final reconcile = asJsonMap(host.widget.results['finance.reconcile']);
  final costs = asJsonMap(host.widget.results['finance.costs']);
  final providers = asJsonMap(host.widget.results['finance.provider_costs']);
  final palette = chartPalette(host.context);
  final components = [
    ChartSlice(host.context.l10n.llmTokens, asJsonNum(charged['llm']), palette[0], display: money(charged['llm'])),
    ChartSlice(
      host.context.l10n.computers,
      asJsonNum(charged['compute']),
      palette[1],
      display: money(charged['compute']),
    ),
    ChartSlice(
      host.context.l10n.agentTime,
      asJsonNum(charged['agent_time']),
      palette[2],
      display: money(charged['agent_time']),
    ),
    ChartSlice(host.context.l10n.apps, asJsonNum(charged['tools']), palette[3], display: money(charged['tools'])),
  ];
  final destinations = [
    ChartSlice(host.context.l10n.creators, asJsonNum(paid['creators']), palette[4], display: money(paid['creators'])),
    ChartSlice(
      host.context.l10n.platform,
      asJsonNum(o['kept']),
      AppColors.successOf(host.context),
      display: money(o['kept']),
    ),
  ];
  final bill = asJsonNum(providers['bill'] ?? providers['total'] ?? costs['compute']);
  final billed = asJsonNum(providers['charged'] ?? charged['compute']);
  final issues = asJsonMaps(reconcile['issues']);
  final balanced = reconcile['ok'] == true;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleFilters<String>(
        selected: host.filter == 'all' || const {'7d', '30d', '90d'}.contains(host.filter) ? host.filter : 'all',
        onSelected: (value) => setPeriod(host, value),
        options: [
          ConsoleFilter('7d', host.context.l10n.last7Days, icon: AppIcons.calendar),
          ConsoleFilter('30d', host.context.l10n.last30Days),
          ConsoleFilter('90d', host.context.l10n.last90Days),
          ConsoleFilter('all', host.context.l10n.allTime, icon: AppIcons.infinity),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleGrid(
        children: [
          ConsoleFigure(
            label: host.context.l10n.income,
            value: money(income['credits_sold']),
            hint: host.context.l10n.creditPacksSoldPurchases(integer(income['purchases'])),
            icon: AppIcons.arrowDownLeft,
            tone: AppColors.successOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.customerSpend,
            value: money(charged['total']),
            hint: host.context.l10n.usedOnWork(credits(charged['total'])),
            icon: AppIcons.chartLine,
          ),
          ConsoleFigure(
            label: host.context.l10n.paidToCreators,
            value: money(paid['creators']),
            hint: host.context.l10n.earnedByPeopleSAgentsAnd,
            icon: AppIcons.people,
            tone: palette[4],
          ),
          ConsoleFigure(
            label: host.context.l10n.netRevenue,
            value: money(o['kept']),
            hint: host.context.l10n.keptByThePlatformBeforeProvider,
            icon: AppIcons.landmark,
            progress: asJsonNum(charged['total']) <= 0 ? null : asJsonNum(o['kept']) / asJsonNum(charged['total']),
            tone: asJsonNum(o['kept']) < 0 ? AppColors.dangerOf(host.context) : AppColors.successOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleGrid(
        maxColumns: 2,
        minTileWidth: 360,
        children: [
          ConsoleSection(
            title: host.context.l10n.whatCustomersSpentItOn,
            child: DonutPanel(center: money(charged['total']), caption: 'spent', slices: components),
          ),
          ConsoleSection(
            title: host.context.l10n.whereItEndedUp,
            child: Column(
              children: [
                StackedBar(slices: destinations, height: 22),
                SizedBox(height: host.context.space(14)),
                ConsoleFact(host.context.l10n.platformLlm, money(paid['platform_llm'])),
                ConsoleFact(host.context.l10n.platformCompute, money(paid['platform_compute'])),
                ConsoleFact(host.context.l10n.platformBots, money(paid['platform_bots'])),
                const Divider(height: 22),
                ConsoleFact(host.context.l10n.unspentCreditsUsersHold, money(o['held_by_users'])),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleSection(
        title: host.context.l10n.computersProviderBillVsWhatYou,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = billed <= 0 ? 0.0 : (billed - bill) / billed;
            final bars = Column(
              children: [
                BarList(
                  items: [
                    ChartSlice(
                      context.l10n.customersCharged,
                      billed,
                      AppColors.successOf(context),
                      display: money(billed),
                    ),
                    ChartSlice(context.l10n.providerBilled, bill, AppColors.warningOf(context), display: money(bill)),
                  ],
                ),
                for (final row in asJsonMaps(providers['by_resource']))
                  ConsoleFact('${row['label'] ?? row['resource']}', money(row['units'] ?? row['cost'])),
              ],
            );
            final gauge = ChartGauge(
              value: margin.clamp(0, 1).toDouble(),
              label: 'margin',
              display: billed <= 0 ? '—' : '${(margin * 100).round()}%',
              color: margin < 0 ? AppColors.dangerOf(context) : AppColors.successOf(context),
              size: 124,
            );
            if (constraints.maxWidth < 520) {
              return Column(
                children: [
                  gauge,
                  SizedBox(height: context.space(12)),
                  bars,
                ],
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
      SizedBox(height: host.context.space(16)),
      ConsoleSection(
        title: host.context.l10n.ledgerCheck,
        trailing: IconButton.filledTonal(
          tooltip: host.context.l10n.reconcileWallets,
          onPressed: host.widget.onRefresh,
          icon: Icon(AppIcons.refreshCw, size: host.context.iconSize(19)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ConsoleStatus(balanced ? 'healthy' : 'error'),
                SizedBox(width: host.context.space(10)),
                Expanded(
                  child: ConsoleText(
                    balanced
                        ? host.context.l10n.balancedWalletsChecked(integer(reconcile['checked']))
                        : host.context.l10n.reconciliationInWallets(
                            issues.length,
                            appL10n.data(issues.length == 1 ? 'issue' : 'issues'),
                            integer(reconcile['checked']),
                          ),
                  ),
                ),
              ],
            ),
            for (final issue in issues)
              Container(
                margin: host.context.insets(const EdgeInsets.only(top: 10)),
                padding: host.context.insets(const EdgeInsets.all(12)),
                decoration: ShapeDecoration(
                  color: AppColors.dangerOf(host.context).withValues(alpha: .1),
                  shape: host.context.style.shape(AppShape.controlOf(host.context)),
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.warning, color: AppColors.dangerOf(host.context), size: host.context.iconSize(20)),
                    SizedBox(width: host.context.space(10)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConsoleText(
                            '${issue['kind']}'.replaceAll('_', ' '),
                            style: TextStyle(fontWeight: host.context.weight(700)),
                          ),
                          SelectableText(
                            '${issue['detail'] ?? ''} · ${issue['account_id'] ?? ''}',
                            style: host.muted(),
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

Widget purchasesPage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['finance.purchases_list']);
  final all = asJsonMaps(response['purchases'] ?? response['transactions']);
  final q = host.search.text.trim().toLowerCase();
  final charged = all.where((p) => '${p['status']}' == 'credited' && p['sandbox'] != true).toList();
  final sandbox = all.where((p) => p['sandbox'] == true).toList();
  final pending = all.where((p) => '${p['status']}' == 'pending').toList();
  final reversed = all.where((p) => '${p['status']}' == 'reversed').toList();
  final rows = all.where((p) {
    final match = switch (host.filter) {
      'live' => '${p['status']}' == 'credited' && p['sandbox'] != true,
      'sandbox' => p['sandbox'] == true,
      'pending' => '${p['status']}' == 'pending',
      'reversed' => '${p['status']}' == 'reversed',
      _ => true,
    };
    return match &&
        (q.isEmpty ||
            '${p['email']} ${p['product_id']} ${p['status']} ${p['transaction_id']} ${p['id']}'.toLowerCase().contains(
              q,
            ));
  }).toList();
  final selectedRows = all.where((p) => host.selected.contains(rowId(p))).toList();
  final selectedSandbox = selectedRows.where((p) => p['sandbox'] == true).length;
  final selectedLive = selectedRows.length - selectedSandbox;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        children: [
          ConsoleFigure(
            label: host.context.l10n.charged,
            value: money(sumOf(charged, 'amount')),
            hint: host.context.l10n.livePurchases(charged.length),
            icon: AppIcons.circleDollarSign,
            tone: AppColors.successOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.sandbox,
            value: money(sumOf(sandbox, 'amount')),
            hint: host.context.l10n.testTransactions(sandbox.length),
            icon: AppIcons.flaskConical,
            tone: AppColors.cyanOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.pending,
            value: money(sumOf(pending, 'amount')),
            hint: '${pending.length} waiting',
            icon: AppIcons.hourglass,
            tone: pending.isEmpty ? null : AppColors.warningOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.reversed,
            value: money(sumOf(reversed, 'amount')),
            hint: '${reversed.length} refunds',
            icon: AppIcons.undo2,
            tone: reversed.isEmpty ? null : AppColors.dangerOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleSection(
        title: host.context.l10n.purchasesByOutcome,
        child: StackedBar(
          height: 20,
          slices: [
            ChartSlice(host.context.l10n.live2, charged.length.toDouble(), AppColors.successOf(host.context)),
            ChartSlice(host.context.l10n.sandbox, sandbox.length.toDouble(), AppColors.cyanOf(host.context)),
            ChartSlice(host.context.l10n.pending, pending.length.toDouble(), AppColors.warningOf(host.context)),
            ChartSlice(host.context.l10n.reversed, reversed.length.toDouble(), AppColors.dangerOf(host.context)),
          ],
        ),
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(host.context.l10n.searchEmailProductOrStatus),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.all, count: all.length),
          ConsoleFilter('live', host.context.l10n.live2, count: charged.length),
          ConsoleFilter('sandbox', host.context.l10n.sandbox, count: sandbox.length),
          ConsoleFilter('pending', host.context.l10n.pending, count: pending.length),
          ConsoleFilter('reversed', host.context.l10n.reversed, count: reversed.length),
        ],
      ),
      AnimatedSize(
        duration: host.context.motion(220),
        curve: host.context.motionCurve,
        child: host.selected.isEmpty
            ? const SizedBox(width: double.infinity)
            : Container(
                margin: host.context.insets(const EdgeInsets.only(top: 12)),
                padding: host.context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8)),
                decoration: ShapeDecoration(
                  color: ThemeRoles.selectedFill(host.context),
                  shape: host.context.style.shapeOf(host.context.corners(999)),
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.listChecks, color: ThemeRoles.selectedInk(host.context)),
                    SizedBox(width: host.context.space(10)),
                    Expanded(
                      child: ConsoleText(
                        '${host.selected.length} selected',
                        style: TextStyle(
                          fontWeight: host.context.weight(700),
                          color: ThemeRoles.selectedInk(host.context),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => host.update(host.selected.clear),
                      child: ConsoleText(host.context.l10n.clear),
                    ),
                    if (selectedLive > 0)
                      OutlinedButton(
                        onPressed: () => labelPurchases(host, selectedRows, true),
                        child: ConsoleText(host.context.l10n.markSandbox(selectedLive)),
                      ),
                    if (selectedLive > 0 && selectedSandbox > 0) SizedBox(width: host.context.space(8)),
                    if (selectedSandbox > 0)
                      FilledButton(
                        onPressed: () => labelPurchases(host, selectedRows, false),
                        child: ConsoleText(host.context.l10n.markLive(selectedSandbox)),
                      ),
                  ],
                ),
              ),
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: all.isEmpty ? host.context.l10n.creditPackSalesWillAppearHere : host.context.l10n.noPurchasesMatch,
        selected: (index) => host.selected.contains(rowId(rows[index])),
        onRowTap: (index) => host.update(() {
          final id = rowId(rows[index]);
          host.selected.contains(id) ? host.selected.remove(id) : host.selected.add(id);
        }),
        columns: [
          const ConsoleColumn('', width: 48),
          ConsoleColumn(host.context.l10n.customer, width: 240),
          ConsoleColumn(host.context.l10n.product, width: 180),
          ConsoleColumn(host.context.l10n.amount, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.status, width: 170),
          ConsoleColumn(host.context.l10n.purchased, width: 150),
          ConsoleColumn(host.context.l10n.transaction, width: 170),
        ],
        rows: [
          for (final p in rows)
            [
              Checkbox(
                value: host.selected.contains(rowId(p)),
                onChanged: (_) => host.update(() {
                  final id = rowId(p);
                  host.selected.contains(id) ? host.selected.remove(id) : host.selected.add(id);
                }),
              ),
              host.personCell('${p['email'] ?? p['account_handle'] ?? 'Unknown'}', shortId(p['account_id'])),
              ConsoleText('${p['product_id'] ?? p['product'] ?? '—'}'),
              ConsoleText(money(p['amount'] ?? p['listed_amount']), textAlign: TextAlign.end),
              Wrap(
                spacing: host.context.space(5),
                runSpacing: host.context.space(4),
                children: [
                  ConsoleStatus('${p['status'] ?? 'pending'}'),
                  if (p['sandbox'] == true) const ConsoleStatus('sandbox'),
                ],
              ),
              ConsoleText(adminDate(p['created_at'] ?? p['purchased_at'])),
              ConsoleText(shortId(p['transaction_id'] ?? p['id'])),
            ],
        ],
      ),
    ],
  );
}

Future<void> labelPurchases(AdminPageHostState host, List<Map<String, dynamic>> purchases, bool sandbox) async {
  await host.widget.onDirectAction('finance', 'purchases_label', {
    'transaction_ids': purchases.map((p) => '${p['transaction_id'] ?? p['id']}').toList(),
    'sandbox': sandbox,
  });
  if (host.mounted) host.update(host.selected.clear);
}

Widget payoutsPage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['finance.payouts_list']);
  final all = asJsonMaps(response['payouts'] ?? response['requests']);
  final pending = all.where((p) => '${p['status']}' == 'pending').toList();
  final paid = all.where((p) => '${p['status']}' == 'paid').toList();
  final rejected = all.where((p) => '${p['status']}' == 'rejected').toList();
  final ordered = [...all]
    ..sort((a, b) {
      // Waiting requests first, then newest.
      final wait = ('${a['status']}' == 'pending' ? 0 : 1).compareTo('${b['status']}' == 'pending' ? 0 : 1);
      return wait != 0 ? wait : '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}');
    });
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        maxColumns: 3,
        children: [
          ConsoleFigure(
            label: host.context.l10n.waitingToPay,
            value: money(sumOf(pending, 'amount')),
            hint: '${pending.length} ${pending.length == 1 ? 'request' : 'requests'}',
            icon: AppIcons.hourglass,
            tone: pending.isEmpty ? null : AppColors.warningOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.markedPaid,
            value: money(sumOf(paid, 'amount')),
            hint: host.context.l10n.thisQueueOnlyAlreadyResolved,
            icon: AppIcons.badgeDollarSign,
            tone: AppColors.successOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.returned,
            value: money(sumOf(rejected, 'amount')),
            hint: '${rejected.length} rejected',
            icon: AppIcons.undo2,
            tone: rejected.isEmpty ? null : AppColors.dangerOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleList(
        title: host.context.l10n.queue,
        subtitle: host.context.l10n.payCreatorsExternallyThenRecordThe,
        rows: [
          for (final p in ordered)
            ConsoleFold(
              leading: AppAvatar('${p['handle'] ?? p['account_id'] ?? '?'}', size: 40),
              title: '${p['handle'] ?? ''}'.isEmpty ? '${p['account_id'] ?? 'Creator'}' : atName(p['handle']),
              subtitle: '${money(p['amount'])} · ${adminDate(p['created_at'])} · ${p['method'] ?? 'external'}',
              status: '${p['status'] ?? 'pending'}',
              open: '${p['status']}' == 'pending' && identical(p, ordered.first),
              children: [
                for (final e in asJsonMap(p['destination']).entries)
                  ConsoleFact(humanKey(e.key), '${e.value}', mono: true),
                if (p['destination'] is String)
                  ConsoleFact(host.context.l10n.destination, '${p['destination']}', mono: true),
                ConsoleFact(host.context.l10n.requestId, '${p['id'] ?? p['request_id']}', mono: true),
                if ('${p['status']}' == 'pending') ...[
                  SizedBox(height: host.context.space(8)),
                  ConsoleChoices([
                    OutlinedButton.icon(
                      onPressed: () => resolvePayout(host, p, 'rejected'),
                      icon: Icon(AppIcons.undo2, size: host.context.iconSize(18)),
                      label: ConsoleText(host.context.l10n.rejectAndReturnFunds),
                    ),
                    FilledButton.icon(
                      onPressed: () => resolvePayout(host, p, 'paid'),
                      icon: Icon(AppIcons.badgeDollarSign, size: host.context.iconSize(18)),
                      label: ConsoleText(host.context.l10n.markPaid),
                    ),
                  ]),
                ],
              ],
            ),
        ],
        empty: host.context.l10n.noPayouts,
        emptyText: host.context.l10n.creatorWithdrawalRequestsWillAppearHere,
        emptyIcon: AppIcons.banknote,
      ),
    ],
  );
}

void resolvePayout(AdminPageHostState host, Map<String, dynamic> p, String status) => host.widget.onAction(
  'finance',
  'payout_resolve',
  {'payout_id': p['id'], 'status': status, '_amount': p['amount'], '_name': p['handle']},
);
