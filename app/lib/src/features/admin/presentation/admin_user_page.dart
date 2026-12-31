import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/admin_reads.dart';
import 'admin_detail.dart';
import 'admin_editors.dart';
import 'admin_format.dart';

/// What the form that changes an account starts with.
Map<String, dynamic> accountForm(Map<String, dynamic> a) => {
  'account': a['id'],
  'handle': a['handle'],
  'email': a['email'],
  'role': a['role'],
  'is_admin': a['is_admin'],
  'status': a['status'],
  'profile': a['profile'] ?? <String, dynamic>{},
};

/// The parts of a person's page, by their names in the address.
enum UserTab { summary, purchases, wallet, profile }

/// One person of the node, for its administrators.
class UserPage extends ConsumerStatefulWidget {
  const UserPage({super.key, required this.id, this.known = const {}, this.tab = '', this.onTab});
  final String id;

  /// What the list knew of them.
  final Map<String, dynamic> known;

  /// The part that is open, a [UserTab]; the first without one.
  final String tab;
  final ValueChanged<String>? onTab;
  @override
  ConsumerState<UserPage> createState() => _UserPageState();
}

class _UserPageState extends ConsumerState<UserPage> with AdminDetail {
  UserTab get tab => UserTab.values.asNameMap()[widget.tab] ?? UserTab.summary;

  late final _account = adminAccountProvider(widget.id);
  Map<String, dynamic> get account => {...widget.known, ...?ref.watch(_account).value};

  late final _money = adminFinanceProvider(widget.id);
  Map<String, dynamic> get finance => ref.watch(_money).value ?? const {};

  @override
  void readAgain() => ref
    ..invalidate(adminReadProvider((namespace: 'users', action: 'accounts_list')))
    ..invalidate(_money);

  void _edit() => act('users', 'account_update', accountForm(account));

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(_account, tellFailure)
      ..listen(_money, tellFailure);
    final read = ref.watch(_account), a = account;
    if (read.hasValue && read.value == null) return const DetailGone();
    if (a.isEmpty && read.hasError) return DetailGone(error: read.error, onRetry: readAgain);
    final name = displayName(a);
    return DetailFrame(
      title: name,
      subtitle: '${atName(a['handle'])} · ${a['email'] ?? ''}',
      avatar: AppAvatar(name, size: 44, avatar: avatarOf(a)),
      tabs: [
        (context.l10n.adminSummary, AppIcons.layoutDashboard),
        (context.l10n.purchases, AppIcons.shoppingBag),
        (context.l10n.wallet, AppIcons.wallet),
        (context.l10n.profileAndAccess, AppIcons.userRoundCog),
      ],
      tab: tab.index,
      onTab: (value) => widget.onTab?.call(UserTab.values[value].name),
      onRefresh: readAgain,
      loading: a.isEmpty || ref.watch(_money.select((read) => read.isLoading && !read.hasValue)),
      menu: AppPopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'delete') {
            act('users', 'account_delete', {'account': a['id'], '_name': name});
          }
        },
        itemBuilder: (_) => [menuItem('delete', AppIcons.trash2, context.l10n.deleteUser, danger: true)],
      ),
      child: switch (tab) {
        UserTab.summary => _summary(),
        UserTab.purchases => _purchases(),
        UserTab.wallet => _wallet(),
        UserTab.profile => _profile(),
      },
    );
  }

  Widget _summary() {
    final m = asJsonMap(finance['summary']).isNotEmpty ? asJsonMap(finance['summary']) : finance;
    final palette = chartPalette(context);
    final kinds = asJsonMaps(m['by_kind'] ?? finance['by_kind']);
    final projects = asJsonMaps(m['projects'] ?? finance['projects']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConsoleGrid(
          children: [
            ConsoleFigure(
              label: context.l10n.balance,
              value: money(m['balance']),
              icon: AppIcons.wallet,
              hint: '${credits(m['balance'])}${asJsonNum(m['locked']) > 0 ? ' · ${credits(m['locked'])} locked' : ''}',
            ),
            ConsoleFigure(
              label: context.l10n.bought,
              value: money(m['bought']),
              icon: AppIcons.shoppingBag,
              tone: AppColors.successOf(context),
              hint: context.l10n.packs(asJsonNum(m['bought_count']).round(), credits(m['bought'])),
            ),
            ConsoleFigure(
              label: context.l10n.addedByAdmin,
              value: money(m['granted']),
              icon: AppIcons.gift,
              tone: AppColors.cyanOf(context),
              hint: credits(m['granted']),
            ),
            ConsoleFigure(
              label: context.l10n.spent,
              value: money(m['spent']),
              icon: AppIcons.trendingDown,
              tone: AppColors.warningOf(context),
              hint: credits(m['spent']),
            ),
          ],
        ),
        SizedBox(height: context.space(16)),
        ConsoleGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            ConsoleSection(
              title: context.l10n.whatWasSpentOn,
              child: DonutPanel(
                size: 132,
                center: money(m['spent']),
                caption: 'spent',
                emptyLabel: context.l10n.nothingSpent,
                slices: [
                  for (final (i, row) in kinds.indexed)
                    ChartSlice(
                      wordOf(context, row['kind'] ?? row['label']),
                      asJsonNum(row['amount'] ?? row['spent']),
                      palette[i % palette.length],
                      display: money(row['amount'] ?? row['spent']),
                    ),
                ],
              ),
            ),
            ConsoleSection(
              title: context.l10n.spentPerProject,
              child: BarList(
                maxItems: 5,
                empty: context.l10n.noProjectSpendingYet,
                items: [
                  for (final row in projects)
                    ChartSlice(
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
    return ConsoleTable(
      empty: context.l10n.noPurchasesForThisUser,
      columns: [
        ConsoleColumn(context.l10n.purchased, width: 160),
        ConsoleColumn(context.l10n.product, width: 220),
        ConsoleColumn(context.l10n.amount, width: 120, align: TextAlign.end),
        ConsoleColumn(context.l10n.status, width: 130),
        ConsoleColumn(context.l10n.transaction, width: 240),
      ],
      rows: [
        for (final p in rows)
          [
            ConsoleText(adminDate(p['created_at'])),
            ConsoleText('${p['product_id'] ?? 'Credit pack'}'),
            ConsoleText(money(p['amount'] ?? p['listed_amount']), textAlign: TextAlign.end),
            ConsoleStatus('${p['status'] ?? 'credited'}'),
            SelectableText('${p['transaction_id'] ?? p['id']}'),
          ],
      ],
    );
  }

  Widget _wallet() {
    final rows = asJsonMaps(finance['ledger'] ?? finance['entries']);
    return ConsoleTable(
      empty: context.l10n.noWalletActivity,
      columns: [
        ConsoleColumn(context.l10n.when, width: 160),
        ConsoleColumn(context.l10n.description, width: 320),
        ConsoleColumn(context.l10n.kind, width: 130),
        ConsoleColumn(context.l10n.amount, width: 130, align: TextAlign.end),
        ConsoleColumn(context.l10n.balance, width: 130, align: TextAlign.end),
      ],
      rows: [
        for (final e in rows)
          [
            ConsoleText(adminDate(e['created_at'])),
            ConsoleText('${e['description'] ?? e['reason'] ?? e['kind']}'),
            AppTag(wordOf(context, e['kind'] ?? e['type'])),
            ConsoleText(
              credits(e['amount']),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: context.weight(700),
                color: asJsonNum(e['amount']) < 0 ? context.palette.ink : context.palette.accentText,
              ),
            ),
            ConsoleText(credits(e['balance']), textAlign: TextAlign.end),
          ],
      ],
    );
  }

  Widget _profile() {
    final a = account;
    final name = displayName(a);
    final disabled = '${a['status']}' == 'disabled';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConsoleSection(
          title: context.l10n.profile,
          trailing: FilledButton.tonalIcon(
            onPressed: _edit,
            icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
            label: ConsoleText(context.l10n.edit),
          ),
          child: Column(
            children: [
              ConsoleFact(context.l10n.name, name),
              ConsoleFact(context.l10n.username, atName(a['handle'])),
              ConsoleFact(context.l10n.email, '${a['email'] ?? '—'}'),
              ConsoleFact(
                context.l10n.role,
                a['is_admin'] == true || '${a['role']}' == 'admin' ? context.l10n.administrator : context.l10n.member,
              ),
              ConsoleFact(context.l10n.joined, adminDate(a['created_at'])),
              ConsoleFact(context.l10n.userId, '${a['id']}', mono: true),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        QuietList(
          children: [
            QuietTile(
              icon: disabled ? AppIcons.lockOpen : AppIcons.blocked,
              label: disabled ? context.l10n.allowSignIn : context.l10n.blockSignIn,
              subtitle: disabled ? context.l10n.currentlyBlocked : context.l10n.dataAndWalletAreKept,
              onTap: _edit,
            ),
            QuietTile(
              icon: AppIcons.rectangleEllipsis,
              label: context.l10n.setNewPassword,
              subtitle: context.l10n.replaceTheirSignInPassword,
              onTap: () => act('users', 'account_password', {'account': a['id'], '_name': name}),
            ),
            QuietTile(
              icon: AppIcons.creditCard,
              label: context.l10n.grantCredits,
              subtitle: context.l10n.addCreditsToTheirWallet,
              onTap: () => act('finance', 'wallet_mint', {'target': a['id'], '_name': name}),
            ),
          ],
        ),
      ],
    );
  }
}
