part of '../account_hub_content.dart';

/// Wallet.
mixin _AccountHubContentWallet on _AccountHubContentBase {
  Widget _walletGroups() {
    final scheme = Theme.of(context).colorScheme;
    final account = asJsonMap(widget.results['finance.account']);
    final wallet = asJsonMap(widget.results['finance.wallet_get']);
    final activity = asJsonMaps(account['transactions']);
    final purchases = asJsonMaps(
      asJsonMap(widget.results['finance.purchases_mine'])['purchases'],
    );
    final balance = wallet['balance'] ?? account['balance'];
    final expiring =
        activity
            .where((t) => '${t['expires_at'] ?? ''}'.isNotEmpty)
            .where((g) => '${g['grant_status']}' != 'expired')
            .toList()
          ..sort(
            (a, b) => '${a['expires_at']}'.compareTo('${b['expires_at']}'),
          );
    final requests = asJsonMaps(
      asJsonMap(widget.results['finance.credit_requests_mine'])['requests'],
    );
    final pending = requests.where((r) => '${r['status']}' == 'pending');
    const shown = 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Balance: the one number people come here for.
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.lg)),
          child: _balanceCard(
            balance: balance,
            locked: wallet['locked'] ?? account['locked'],
            bought: account['bought'],
            spent: account['spent'],
          ),
        ),
        if (expiring.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.creditsThatExpire,
            footer:
                context.l10n.grantedCreditsAreUsedFirstAnd,
            children: [
              for (final g in expiring)
                QuietTile(
                  icon: AppIcons.hourglass,
                  label: '${g['base_description'] ?? appL10n.data('Granted credits')}',
                  subtitle: context.l10n.expires2(accountDate(g['expires_at'])),
                  trailing: Text(
                    signedCredits(g['amount']),
                    style: TextStyle(fontWeight: context.weight(700)),
                  ),
                ),
            ],
          ),
        SettingsGroup(
          children: [
            QuietTile(
              icon: AppIcons.handHeart,
              label: context.l10n.complimentaryCredits,
              subtitle: pending.isEmpty
                  ? context.l10n.askTheNodeAdminForFree
                  : context.l10n.yourRequestIsWaitingForReview,
              trailing: pending.isEmpty ? null : SettingsPill(context.l10n.pending),
              onTap: pending.isEmpty
                  ? () => widget.onAction('finance', 'credit_request', const {})
                  : null,
            ),
          ],
        ),
        SettingsGroup(
          caption: context.l10n.activity,
          footer: activity.length > shown
              ? context.l10n.latestOfEntries(shown, activity.length)
              : null,
          children: activity.isEmpty
              ? [
                  SettingsEmpty(
                    icon: AppIcons.receiptText,
                    title: context.l10n.noWalletActivityYet,
                    message: context.l10n.topUpsGrantsAndSpendingWill,
                  ),
                ]
              : [
                  for (final e in activity.take(shown))
                    QuietTile(
                      icon: asJsonNum(e['amount']) >= 0
                          ? AppIcons.arrowDownLeft
                          : AppIcons.arrowUpRight,
                      label: '${e['description'] ?? ''}'.isEmpty
                          ? context.l10n.walletEntry
                          : '${e['description']}',
                      subtitle: [
                        accountDate(e['created_at']),
                        if (e['grant_status'] == 'expired') 'expired',
                      ].join(' · '),
                      trailing: Text(
                        signedCredits(e['amount']),
                        style: TextStyle(
                          fontWeight: context.weight(700),
                          color: asJsonNum(e['amount']) >= 0
                              ? AppColors.successOf(context)
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                ],
        ),
        if (purchases.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.purchases,
            children: [
              for (final p in purchases)
                QuietTile(
                  icon: AppIcons.receiptText,
                  label: '${p['product_id'] ?? p['product'] ?? appL10n.data('Credit pack')}',
                  subtitle:
                      '${accountDate(p['created_at'])} · ${p['status'] ?? 'credited'}',
                  trailing: Text(
                    credits(p['amount'] ?? p['credits']),
                    style: TextStyle(fontWeight: context.weight(700)),
                  ),
                ),
            ],
          ),
        if (widget.results.containsKey('usage.projects')) _usageGroup(),
      ],
    );
  }

  Widget _usageGroup() {
    final usage = asJsonMaps(asJsonMap(widget.results['usage.projects'])['projects']);
    final totalSpend = usage.fold<double>(
      0,
      (sum, row) => sum + asJsonNum(row['spent']),
    );
    return SettingsGroup(
      caption: context.l10n.usageByProject,
      footer: usage.isEmpty
          ? null
          : context.l10n.totalAcrossProjects2(credits(totalSpend), usd(totalSpend), usage.length),
      children: usage.isEmpty
          ? [
              SettingsEmpty(
                icon: AppIcons.chartLine,
                title: context.l10n.noProjectUsageYet,
              ),
            ]
          : [
              for (final p in usage)
                QuietTile(
                  icon: AppIcons.folder,
                  label: '${p['space_name'] ?? p['name'] ?? 'Project'}',
                  subtitle:
                      context.l10n.agentModels(credits(p['agent_time']), credits(p['llm'])),
                  trailing: Text(
                    credits(p['spent']),
                    style: TextStyle(fontWeight: context.weight(700)),
                  ),
                  onTap: () => widget.onAction('usage', 'summary', {
                    'space': p['space_id'],
                    'limit': 500,
                  }),
                ),
            ],
    );
  }

  Widget _wallet() {
    final account = asJsonMap(widget.results['finance.account']);
    final wallet = asJsonMap(widget.results['finance.wallet_get']);
    // The caller's own wallet activity, signed from their side (finance.ledger_list
    // is the node's whole ledger, not this person's).
    final activity = asJsonMaps(account['transactions']);
    final purchases = asJsonMaps(
      asJsonMap(widget.results['finance.purchases_mine'])['purchases'],
    );
    final balance = wallet['balance'] ?? account['balance'];
    // Credits granted with an end date: finance.account marks the ledger
    // entries that added them with when they lapse (or lapsed).
    final active =
        activity
            .where((t) => '${t['expires_at'] ?? ''}'.isNotEmpty)
            .where((g) => '${g['grant_status']}' != 'expired')
            .toList()
          ..sort(
            (a, b) => '${a['expires_at']}'.compareTo('${b['expires_at']}'),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: context.space(10),
          runSpacing: context.space(10),
          children: [
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.availableBalance,
                value: credits(balance),
                hint: usd(balance),
                color: AppColors.primaryOf(context),
                live: true,
              ),
            ),
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.locked,
                value: credits(wallet['locked'] ?? account['locked']),
                hint: context.l10n.reservedForActiveWork,
              ),
            ),
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.lifetimeBought,
                value: credits(account['bought']),
                hint: context.l10n.creditPacks(purchases.length),
              ),
            ),
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.lifetimeSpent,
                value: credits(account['spent']),
                hint: context.l10n.acrossProjects,
              ),
            ),
          ],
        ),
        if (active.isNotEmpty) ...[
          SizedBox(height: context.space(18)),
          AdminSectionCard(
            title: context.l10n.creditsThatExpire,
            icon: AppIcons.hourglass,
            subtitle:
                context.l10n.grantedCreditsAreUsedFirstAnd,
            child: Column(
              children: [
                for (final g in active)
                  AdminKeyValue(
                    '${g['base_description'] ?? appL10n.data('Granted credits')} · ${signedCredits(g['amount'])}',
                    'expires ${accountDate(g['expires_at'])}',
                  ),
              ],
            ),
          ),
        ],
        SizedBox(height: context.space(18)),
        _creditRequests(),
        SizedBox(height: context.space(18)),
        Row(
          children: [
            Expanded(child: EyebrowLabel(context.l10n.walletActivity)),
            if (widget.balePay.canBuy && widget.onBalePay != null) ...[
              FilledButton.icon(
                key: const Key('wallet-bale-pay-wide'),
                onPressed: widget.onBalePay,
                icon: Icon(AppIcons.banknote, size: context.iconSize(17)),
                label: Text(context.l10n.buyWithBale),
              ),
              SizedBox(width: context.space(8)),
            ],
            FilledButton.icon(
              onPressed: () =>
                  widget.onAction('finance', 'purchase_confirm', const {}),
              icon: Icon(AppIcons.creditCard, size: context.iconSize(17)),
              label: Text(context.l10n.addCredits),
            ),
          ],
        ),
        SizedBox(height: context.space(9)),
        AdminDataTable(
          empty: context.l10n.noWalletActivityYet2,
          columns: [
            AdminTableColumn(context.l10n.when, width: 170),
            AdminTableColumn(context.l10n.description, width: 340),
            AdminTableColumn(context.l10n.type, width: 130),
            AdminTableColumn(context.l10n.amount, width: 130, align: TextAlign.end),
          ],
          rows: [
            for (final e in activity)
              [
                Text(accountDate(e['created_at'])),
                Text(
                  '${e['description'] ?? ''}'.isEmpty
                      ? context.l10n.walletEntry
                      : '${e['description']}',
                ),
                AdminStatusPill(
                  e['grant_status'] == 'expired'
                      ? 'expired'
                      : '${e['type'] ?? 'entry'}',
                ),
                Text(signedCredits(e['amount']), textAlign: TextAlign.end),
              ],
          ],
        ),
        if (purchases.isNotEmpty) ...[
          SizedBox(height: context.space(18)),
          SoftCard(
            padding: context.insets(const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
            )),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(context.l10n.purchases),
                SizedBox(height: context.space(AppSpacing.sm)),
                QuietList(
                  children: [
                    for (final p in purchases)
                      QuietTile(
                        icon: AppIcons.receiptText,
                        label:
                            '${p['product_id'] ?? p['product'] ?? appL10n.data('Credit pack')}',
                        subtitle: accountDate(p['created_at']),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              credits(p['amount'] ?? p['credits']),
                              style: TextStyle(
                                fontWeight: context.weight(700),
                              ),
                            ),
                            AdminStatusPill('${p['status'] ?? 'credited'}'),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        // Usage is melted into the wallet so spend and balance live together.
        if (widget.results.containsKey('usage.projects')) ...[
          SizedBox(height: context.space(28)),
          EyebrowLabel(context.l10n.usage),
          SizedBox(height: context.space(12)),
          _usage(),
        ],
      ],
    );
  }

  Widget _usage() {
    final response = asJsonMap(widget.results['usage.projects']);
    final rows = asJsonMaps(response['projects']);
    final total = rows.fold<double>(0, (sum, row) => sum + asJsonNum(row['spent']));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: context.space(10),
          runSpacing: context.space(10),
          children: [
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.totalSpend,
                value: credits(total),
                hint: usd(total),
                color: AppColors.primaryOf(context),
              ),
            ),
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.projects2,
                value: '${rows.length}',
                hint: context.l10n.withRecordedUsage,
              ),
            ),
            SizedBox(
              width: 168,
              child: FleetMetric(
                label: context.l10n.events,
                value: '${response['events'] ?? response['event_count'] ?? 0}',
                hint: context.l10n.billableActivity,
              ),
            ),
          ],
        ),
        SizedBox(height: context.space(18)),
        AdminDataTable(
          empty: context.l10n.noProjectUsageYet2,
          columns: [
            AdminTableColumn(context.l10n.project, width: 260),
            AdminTableColumn(context.l10n.agent, width: 120, align: TextAlign.end),
            AdminTableColumn(context.l10n.compute, width: 120, align: TextAlign.end),
            AdminTableColumn(context.l10n.apps, width: 120, align: TextAlign.end),
            AdminTableColumn(context.l10n.models, width: 120, align: TextAlign.end),
            AdminTableColumn(context.l10n.total, width: 130, align: TextAlign.end),
            AdminTableColumn(context.l10n.details, width: 130, align: TextAlign.end),
          ],
          rows: [
            for (final p in rows)
              [
                primary(
                  '${p['space_name'] ?? p['name'] ?? 'Project'}',
                  '${p['space_id'] ?? ''}',
                ),
                Text(credits(p['agent_time']), textAlign: TextAlign.end),
                Text(credits(p['compute']), textAlign: TextAlign.end),
                Text(credits(p['tools']), textAlign: TextAlign.end),
                Text(credits(p['llm']), textAlign: TextAlign.end),
                Text(credits(p['spent']), textAlign: TextAlign.end),
                TextButton(
                  onPressed: () => widget.onAction('usage', 'summary', {
                    'space': p['space_id'],
                    'limit': 500,
                  }),
                  child: Text(context.l10n.open),
                ),
              ],
          ],
        ),
      ],
    );
  }

  Widget _creditRequests() {
    final requests = asJsonMaps(
      asJsonMap(widget.results['finance.credit_requests_mine'])['requests'],
    );
    final pending = requests
        .where((r) => '${r['status']}' == 'pending')
        .toList();
    return AdminSectionCard(
      title: context.l10n.complimentaryCredits,
      subtitle: pending.isEmpty
          ? context.l10n.askTheNodeAdminForFree2
          : context.l10n.youHaveARequestWaitingFor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in pending.take(3))
            AdminKeyValue(
              '${r['reason'] ?? 'Credit request'}',
              'pending · ${accountDate(r['created_at'])}',
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: pending.isNotEmpty
                  ? null
                  : () =>
                        widget.onAction('finance', 'credit_request', const {}),
              icon: Icon(AppIcons.handHeart, size: context.iconSize(17)),
              label: Text(
                pending.isNotEmpty ? context.l10n.requestPending : context.l10n.applyForCredits,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
