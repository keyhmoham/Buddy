import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

class UserDialog extends StatefulWidget {
  const UserDialog({
    required this.account,
    required this.onAction,
    required this.onEdit,
    required this.loadFinance,
    this.initialTab = 0,
  });
  final Map<String, dynamic> account;
  final AdminAction onAction;
  final VoidCallback onEdit;
  final Future<dynamic> Function() loadFinance;
  final int initialTab;
  @override
  State<UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<UserDialog> {
  late int tab = widget.initialTab;
  bool loading = true;
  Map<String, dynamic> finance = const {};
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    // Refreshing keeps the current figures visible until new ones arrive.
    try {
      final value = asJsonMap(await widget.loadFinance());
      if (mounted) setState(() => finance = value);
    } catch (_) {
      // The caller already reported the failure.
    } finally {
      if (mounted && loading) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    final name = displayName(a);
    return DetailFrame(
      title: name,
      subtitle: '@${a['handle']} · ${a['email'] ?? ''}',
      avatar: AdminAvatar(name, size: 44, avatar: avatarOf(a)),
      tabs: const [
        ('Summary', AppIcons.layoutDashboard),
        ('Purchases', AppIcons.shoppingBag),
        ('Wallet', AppIcons.wallet),
        ('Profile & access', AppIcons.userRoundCog),
      ],
      tab: tab,
      onTab: (value) => setState(() => tab = value),
      onRefresh: load,
      loading: loading,
      menu: AppPopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'delete') {
            widget.onAction('users', 'account_delete', {
              'account': a['id'],
              '_name': name,
            });
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: const Icon(AppIcons.trash2),
              title: AdminText(context.l10n.deleteUser),
            ),
          ),
        ],
      ),
      child: switch (tab) {
        0 => _summary(),
        1 => _purchases(),
        2 => _wallet(),
        _ => _profile(),
      },
    );
  }

  Widget _summary() {
    final m = asJsonMap(finance['summary']).isNotEmpty
        ? asJsonMap(finance['summary'])
        : finance;
    final palette = adminPalette(context);
    final kinds = asJsonMaps(m['by_kind'] ?? finance['by_kind']);
    final projects = asJsonMaps(m['projects'] ?? finance['projects']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          children: [
            AdminStatCard(
              label: context.l10n.balance,
              value: money(m['balance']),
              icon: AppIcons.wallet,
              hint:
                  '${credits(m['balance'])}${asJsonNum(m['locked']) > 0 ? ' · ${credits(m['locked'])} locked' : ''}',
            ),
            AdminStatCard(
              label: context.l10n.bought,
              value: money(m['bought']),
              icon: AppIcons.shoppingBag,
              tone: AppColors.successOf(context),
              hint:
                  context.l10n.packs("${m['bought_count'] ?? 0}", credits(m['bought'])),
            ),
            AdminStatCard(
              label: context.l10n.addedByAdmin,
              value: money(m['granted']),
              icon: AppIcons.gift,
              tone: AppColors.cyanOf(context),
              hint: credits(m['granted']),
            ),
            AdminStatCard(
              label: context.l10n.spent,
              value: money(m['spent']),
              icon: AppIcons.trendingDown,
              tone: AppColors.warningOf(context),
              hint: credits(m['spent']),
            ),
          ],
        ),
        SizedBox(height: context.space(16)),
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            AdminSectionCard(
              title: context.l10n.whatWasSpentOn,
              icon: AppIcons.chartPie,
              child: AdminDonutPanel(
                size: 132,
                center: money(m['spent']),
                caption: 'spent',
                emptyLabel: context.l10n.nothingSpent,
                slices: [
                  for (final (i, row) in kinds.indexed)
                    AdminChartSlice(
                      '${row['kind'] ?? row['label']}',
                      asJsonNum(row['amount'] ?? row['spent']),
                      palette[i % palette.length],
                      display: money(row['amount'] ?? row['spent']),
                    ),
                ],
              ),
            ),
            AdminSectionCard(
              title: context.l10n.spentPerProject,
              icon: AppIcons.folder,
              child: AdminBarList(
                maxItems: 5,
                empty: context.l10n.noProjectSpendingYet,
                items: [
                  for (final row in projects)
                    AdminChartSlice(
                      '${row['name'] ?? row['space_name'] ?? row['space_id']}',
                      asJsonNum(row['spent']),
                      palette[1],
                      display: money(row['spent']),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _purchases() {
    final rows = asJsonMaps(finance['purchases']);
    return AdminDataTable(
      empty: context.l10n.noPurchasesForThisUser,
      columns: [
        AdminTableColumn(context.l10n.purchased, width: 160),
        AdminTableColumn(context.l10n.product, width: 220),
        AdminTableColumn(context.l10n.amount, width: 120, align: TextAlign.end),
        AdminTableColumn(context.l10n.status, width: 130),
        AdminTableColumn(context.l10n.transaction, width: 240),
      ],
      rows: [
        for (final p in rows)
          [
            AdminText(adminDate(p['created_at'])),
            AdminText('${p['product_id'] ?? 'Credit pack'}'),
            AdminText(
              money(p['amount'] ?? p['listed_amount']),
              textAlign: TextAlign.end,
            ),
            AdminStatusPill('${p['status'] ?? 'credited'}'),
            SelectableText('${p['transaction_id'] ?? p['id']}'),
          ],
      ],
    );
  }

  Widget _wallet() {
    final rows = asJsonMaps(finance['ledger'] ?? finance['entries']);
    return AdminDataTable(
      empty: context.l10n.noWalletActivity,
      columns: [
        AdminTableColumn(context.l10n.when, width: 160),
        AdminTableColumn(context.l10n.description, width: 320),
        AdminTableColumn(context.l10n.kind, width: 130),
        AdminTableColumn(context.l10n.amount, width: 130, align: TextAlign.end),
        AdminTableColumn(context.l10n.balance, width: 130, align: TextAlign.end),
      ],
      rows: [
        for (final e in rows)
          [
            AdminText(adminDate(e['created_at'])),
            AdminText('${e['description'] ?? e['reason'] ?? e['kind']}'),
            AdminPageContentTag('${e['kind'] ?? e['type']}'),
            AdminText(
              credits(e['amount']),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: context.weight(700),
                color: asJsonNum(e['amount']) < 0
                    ? AppColors.dangerOf(context)
                    : AppColors.successOf(context),
              ),
            ),
            AdminText(credits(e['balance']), textAlign: TextAlign.end),
          ],
      ],
    );
  }

  Widget _profile() {
    final a = widget.account;
    final name = displayName(a);
    final disabled = '${a['status']}' == 'disabled';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionCard(
          title: context.l10n.profile,
          icon: AppIcons.idCard,
          trailing: FilledButton.tonalIcon(
            onPressed: widget.onEdit,
            icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
            label: AdminText(context.l10n.edit),
          ),
          child: Column(
            children: [
              AdminKeyValue(context.l10n.name, name),
              AdminKeyValue(context.l10n.username, '@${a['handle']}'),
              AdminKeyValue(context.l10n.email, '${a['email'] ?? '—'}'),
              AdminKeyValue(
                context.l10n.role,
                a['is_admin'] == true || '${a['role']}' == 'admin'
                    ? 'Administrator'
                    : 'Member',
              ),
              AdminKeyValue(context.l10n.joined, adminDate(a['created_at'])),
              AdminKeyValue(context.l10n.userId, '${a['id']}', mono: true),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        AdminGrid(
          maxColumns: 3,
          minTileWidth: 220,
          children: [
            ActionTile(
              icon: disabled ? AppIcons.lockOpen : AppIcons.blocked,
              title: disabled ? context.l10n.allowSignIn : context.l10n.blockSignIn,
              subtitle: disabled
                  ? context.l10n.currentlyBlocked
                  : context.l10n.dataAndWalletAreKept,
              tone: disabled ? AppColors.successOf(context) : AppColors.dangerOf(context),
              onTap: widget.onEdit,
            ),
            ActionTile(
              icon: AppIcons.rectangleEllipsis,
              title: context.l10n.setNewPassword,
              subtitle: context.l10n.replaceTheirSignInPassword,
              onTap: () => widget.onAction('users', 'account_password', {
                'account': a['id'],
                '_name': name,
              }),
            ),
            ActionTile(
              icon: AppIcons.creditCard,
              title: context.l10n.grantCredits,
              subtitle: context.l10n.addCreditsToTheirWallet,
              tone: AppColors.successOf(context),
              onTap: () => widget.onAction('finance', 'wallet_mint', {
                'target': a['id'],
                '_name': name,
              }),
            ),
          ],
        ),
      ],
    );
  }
}

/// A large tappable action with an icon badge.
class ActionTile extends StatelessWidget {
  const ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tone,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = tone ?? scheme.primary;
    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)+ 4),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(18)),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: .16),
                  shape: context.style.shape(context.corner(16)),
                ),
                child: Icon(icon, color: color),
              ),
              SizedBox(width: context.space(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdminText(
                      title,
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    SizedBox(height: context.space(2)),
                    AdminText(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
