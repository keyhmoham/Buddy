import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/capitalized.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/format_bytes.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';

class DeveloperOverview extends DeveloperPage {
  const DeveloperOverview({
    super.key,
    required super.org,
    required this.personal,
    required this.role,
    required this.onOrgsChanged,
  });
  final bool personal;
  final String role;
  final VoidCallback onOrgsChanged;

  @override
  ConsumerState<DeveloperOverview> createState() => _OverviewState();
}

class _OverviewState extends DeveloperPageState<DeveloperOverview> {
  @override
  DeveloperRead get read => developerOverviewProvider(widget.org);

  Future<void> _fund() async {
    final raw = await askText(
      context,
      title: context.l10n.addFunds,
      label: context.l10n.amountInDollars,
      hint: '10',
      action: context.l10n.add2,
    );
    final usd = double.tryParse((raw ?? '').trim());
    if (usd == null || usd <= 0) return;
    await change(() => call('wallet_fund', {'amount': usdToLedger(usd)}));
  }

  Future<void> _cap() async {
    final settings = asJsonMap(data['settings']);
    final raw = await askText(
      context,
      title: context.l10n.monthlySpendingCap,
      label: context.l10n.dollarsAMonth0NoCap,
      initial: asJsonNum(settings['accountMonthlyCap']) > 0
          ? compactDecimal(ledgerToUsd(asJsonNum(settings['accountMonthlyCap'])))
          : '',
    );
    if (raw == null) return;
    final usd = double.tryParse(raw.trim().isEmpty ? '0' : raw.trim());
    if (usd == null || usd < 0) return;
    await change(
      () => call('settings_save', {
        'settings': {...settings, 'accountMonthlyCap': usdToLedger(usd)},
      }),
    );
  }

  Future<void> _rename() async {
    final name = await askText(context, title: context.l10n.renameOrganization, label: context.l10n.name);
    if (name == null) return;
    try {
      await call('org_rename', {'name': name});
      widget.onOrgsChanged();
    } catch (e) {
      say(errorText(e));
    }
  }

  Future<void> _delete() async {
    if (!await askFirst(
      context,
      title: context.l10n.deleteThisOrganization,
      text: context.l10n.itsKeysStopWorkingAndIts,
      action: context.l10n.delete2,
      danger: true,
    )) {
      return;
    }
    try {
      await call('org_delete');
      widget.onOrgsChanged();
    } catch (e) {
      say(errorText(e));
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final wallet = asJsonMap(data['wallet']);
    final settings = asJsonMap(data['settings']);
    final total = asJsonMap(asJsonMap(data['usage'])['total']);
    final cap = asJsonNum(settings['accountMonthlyCap']);
    final spent = asJsonNum(settings['spentMonth']);
    final entries = asJsonMaps(wallet['entries']).take(10).toList();
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConsoleTitle(
            l10n.money,
            trailing: widget.personal
                ? null
                : PageActions([PageAction(l10n.addFunds, AppIcons.plus, _fund, main: true)]),
          ),
          ConsoleGrid(
            maxColumns: 3,
            children: [
              ConsoleFigure(
                icon: AppIcons.wallet,
                label: l10n.balance,
                value: usd(wallet['balance']),
                hint: widget.personal ? l10n.yourOwnWallet : l10n.thisOrganization,
              ),
              ConsoleFigure(
                icon: AppIcons.calendar,
                label: l10n.thisMonth2,
                value: usd(spent),
                hint: cap > 0 ? l10n.ofACap(usd(cap)) : l10n.developerSetCap,
                progress: cap > 0 ? spent / cap : null,
                onTap: _cap,
              ),
              ConsoleFigure(
                icon: AppIcons.chartLine,
                label: l10n.last30Days,
                value: usd(total['spend']),
                hint: l10n.requestsFailed2(count(total['requests']), count(total['errors'])),
              ),
            ],
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConsoleTitle(l10n.callingTheApi),
          ListCard(
            children: [
              if (kDeveloperApiBase.isNotEmpty)
                ConsoleRow(
                  leading: const IconTile(AppIcons.link),
                  title: l10n.developerBaseAddress,
                  subtitle: kDeveloperApiBase,
                  copyable: true,
                  actions: [copyAction(l10n.copyBaseUrl, kDeveloperApiBase)],
                ),
              DeveloperNote(icon: AppIcons.brain, title: l10n.models, text: l10n.modelsOpenAiCompatibleCalls),
              DeveloperNote(
                icon: AppIcons.layers,
                title: l10n.data('Platform API'),
                text: l10n.platformPostV1PlatformNamespaceAction,
              ),
            ],
          ),
        ],
      ),
      if (entries.isNotEmpty)
        ConsoleList(
          title: l10n.recentMovements,
          empty: l10n.nothingYet,
          rows: [
            for (final e in entries)
              ConsoleRow(
                title: '${e['description']}',
                titleLines: 2,
                subtitle: developerDate(e['at']),
                end: _Amount(usd(e['amount'])),
              ),
          ],
        ),
      if (!widget.personal && widget.role == 'owner')
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConsoleTitle(l10n.organization),
            ListCard(
              children: [
                QuietTile(icon: AppIcons.pencil, label: l10n.rename, onTap: _rename),
                QuietTile(icon: AppIcons.trash2, label: l10n.deleteOrganization, danger: true, onTap: _delete),
              ],
            ),
          ],
        ),
    ];
  }
}

/// Money at the end of a row.
class _Amount extends StatelessWidget {
  const _Amount(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppRow.titleStyle(context));
}

class Usage extends DeveloperPage {
  const Usage({super.key, required super.org});
  @override
  ConsumerState<Usage> createState() => _UsageState();
}

class _UsageState extends DeveloperPageState<Usage> {
  @override
  DeveloperRead get read => developerUsageProvider(widget.org);

  Widget _rows(String title, List<Json> rows) => ConsoleList(
    title: title,
    empty: context.l10n.nothingYet,
    rows: [
      for (final r in rows)
        ConsoleRow(
          title: '${r['name']}',
          subtitle: context.l10n.requestsTokens(count(r['requests']), count(r['tokens'])),
          end: _Amount(usd(r['spend'])),
        ),
    ],
  );

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final days = ref.watch(developerUsageDaysProvider);
    final total = asJsonMap(data['total']);
    final points = asJsonMaps(data['days']);
    final ink = Theme.of(context).colorScheme.primary;
    return [
      DeveloperStack([
        ConsoleFilters<int>(
          options: [
            for (final d in const [7, 30, 90]) ConsoleFilter(d, l10n.developerPeriodDays('$d')),
          ],
          selected: days,
          onSelected: (d) => ref.read(developerUsageDaysProvider.notifier).pick(d),
        ),
        ConsoleGrid(
          maxColumns: 3,
          children: [
            ConsoleFigure(icon: AppIcons.wallet, label: l10n.spend, value: usd(total['spend'])),
            ConsoleFigure(
              icon: AppIcons.zap,
              label: l10n.requests,
              value: count(total['requests']),
              hint: l10n.developerFailedCount(count(total['errors'])),
            ),
            ConsoleFigure(
              icon: AppIcons.arrowLeftRight,
              label: l10n.tokens,
              value: '${count(total['tokensIn'])} / ${count(total['tokensOut'])}',
              hint: l10n.inOut,
            ),
          ],
        ),
      ]),
      if (points.any((p) => asJsonNum(p['spend']) > 0))
        ConsoleSection(
          title: l10n.developerSpendByDay,
          child: ColumnChart(
            columns: [
              for (final p in points)
                ChartColumn('${p['day']}', [
                  ChartSlice(l10n.spend, asJsonNum(p['spend']), ink, display: usd(p['spend'])),
                ]),
            ],
          ),
        ),
      for (final (title, rows) in [
        (l10n.byModel, asJsonMaps(data['byModel'])),
        (l10n.byKey, asJsonMaps(data['byKey'])),
        (l10n.byService, asJsonMaps(data['byService'])),
      ])
        if (rows.isNotEmpty) _rows(title, rows),
    ];
  }
}

class Logs extends DeveloperPage {
  const Logs({super.key, required super.org});
  @override
  ConsumerState<Logs> createState() => _LogsState();
}

class _LogsState extends DeveloperPageState<Logs> {
  late final query = TextEditingController(text: ref.read(developerLogsAskProvider).query);
  Timer? _pause;

  @override
  void dispose() {
    _pause?.cancel();
    query.dispose();
    super.dispose();
  }

  @override
  DeveloperRead get read => developerLogsProvider(widget.org);

  void _ask(LogsAsk ask) => ref.read(developerLogsAskProvider.notifier).pick(ask);

  void _open(Json l) {
    String pretty(dynamic v) => v == null ? '—' : const JsonEncoder.withIndent('  ').convert(v);
    final other = l['requestedModel'] != null && l['requestedModel'] != l['model'];
    showNote(
      context,
      title: '${l['method']} ${l['path']}',
      text: [
        context.l10n.logStatusLine('${l['status']}', '${l['latencyMs']}', usd(l['cost'])),
        context.l10n.logModelLine(
          '${l['model'] ?? '—'}',
          other ? context.l10n.logAskedFor('${l['requestedModel']}') : '',
        ),
        context.l10n.logKeyLine('${l['keyName']}', developerDate(l['at'])),
      ].join('\n'),
      maxWidth: 680,
      children: [
        if ('${l['error'] ?? ''}'.isNotEmpty) CopyBox('${l['error']}', label: context.l10n.error),
        CopyBox(pretty(l['request']), label: context.l10n.logRequestTitle),
        CopyBox(pretty(l['response']), label: context.l10n.logResponseTitle),
      ],
    );
  }

  /// Asks the node once the typing pauses.
  void _typed(String text) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _ask((status: ref.read(developerLogsAskProvider).status, query: text.trim()));
    });
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final status = ref.watch(developerLogsAskProvider).status;
    final logs = asJsonMaps(data['logs']);
    return [
      DeveloperStack([
        ConsoleSearchField(controller: query, hint: l10n.searchPathModelOrKey, onChanged: _typed),
        ConsoleFilters<String>(
          options: [
            ConsoleFilter('', l10n.all),
            ConsoleFilter('success', l10n.succeeded),
            ConsoleFilter('error', l10n.failed),
          ],
          selected: status,
          onSelected: (v) => _ask((status: v, query: query.text.trim())),
        ),
        ListCard(
          children: [
            if (logs.isEmpty) ConsoleEmpty(l10n.noRequestsYet, '', icon: AppIcons.receiptText),
            for (final l in logs)
              ConsoleRow(
                leading: asJsonNum(l['status']) >= 400
                    ? const IconTile(AppIcons.circleAlert, danger: true)
                    : const IconTile(AppIcons.circleCheck),
                title: '${l['method']} ${l['path']}',
                subtitle: l10n.ms(
                  developerDate(l['at']),
                  "${l['model'] ?? '—'}",
                  "${l['keyName']}",
                  "${l['latencyMs']}",
                ),
                end: _Amount(usd(l['cost'])),
                onTap: () => _open(l),
              ),
          ],
        ),
      ]),
    ];
  }
}

class Storage extends DeveloperPage {
  const Storage({super.key, required super.org});
  @override
  ConsumerState<Storage> createState() => _StorageState();
}

class _StorageState extends DeveloperPageState<Storage> {
  @override
  DeveloperRead get read => developerStorageProvider(widget.org);

  Future<void> _delete(Json f) async {
    if (await askFirst(
      context,
      title: context.l10n.delete("${f['name']}"),
      text: context.l10n.theFileIsRemovedForGood,
      action: context.l10n.delete2,
      danger: true,
    )) {
      await change(() => call('file_delete', {'id': f['id']}));
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final info = asJsonMap(data['info']);
    return [
      ConsoleGrid(
        maxColumns: 3,
        children: [
          ConsoleFigure(
            icon: AppIcons.cloud,
            label: l10n.stored,
            value: _bytes(info['usedBytes']),
            hint: l10n.developerFilesCount(count(info['files'])),
          ),
          ConsoleFigure(
            icon: AppIcons.wallet,
            label: l10n.aMonth,
            value: usd(info['perMonth']),
            hint: l10n.perGb(usd(info['priceGbMonth'])),
          ),
          ConsoleFigure(icon: AppIcons.file, label: l10n.largestFile, value: _bytes(info['maxFileBytes'])),
        ],
      ),
      ConsoleList(
        title: l10n.files,
        empty: l10n.developerNoFiles,
        emptyText: l10n.filesYourCodeUploadsThroughThe,
        emptyIcon: AppIcons.file,
        rows: [
          for (final f in asJsonMaps(data['files']))
            ConsoleRow(
              leading: const IconTile(AppIcons.file),
              title: '${f['name']}',
              subtitle: '${_bytes(f['size'])} · ${f['mime']} · ${developerDate(f['createdAt'])}',
              actions: [RowAction(l10n.deleteFile, AppIcons.trash2, () => _delete(f), danger: true)],
            ),
        ],
      ),
    ];
  }
}

class Team extends DeveloperPage {
  const Team({super.key, required super.org, required this.personal});
  final bool personal;
  @override
  ConsumerState<Team> createState() => _TeamState();
}

class _TeamState extends DeveloperPageState<Team> {
  static const roles = ['admin', 'developer', 'viewer'];

  @override
  DeveloperRead get read => developerTeamProvider(widget.org);

  Future<void> _invite() async {
    final handle = await askText(
      context,
      title: context.l10n.inviteSomeone,
      label: context.l10n.username,
      hint: 'ada',
      action: context.l10n.next,
    );
    if (handle == null || !mounted) return;
    final role = await showSettingsChoice<String>(
      context,
      title: context.l10n.joinsAs(handle.replaceFirst('@', '')),
      value: '',
      choices: [for (final r in roles) AppChoice(r, context.l10n.data(capitalized(r)))],
    );
    if (role == null) return;
    await change(() => call('member_invite', {'handle': handle.replaceFirst('@', ''), 'role': role}));
  }

  Future<void> _role(Json m) async {
    final role = await showSettingsChoice<String>(
      context,
      title: context.l10n.role,
      hint: '${m['name'] ?? m['handle']}',
      value: '${m['role']}',
      choices: [for (final r in roles) AppChoice(r, context.l10n.data(capitalized(r)))],
    );
    if (role != null && role != m['role']) await change(() => call('member_role', {'member': m['id'], 'role': role}));
  }

  Future<void> _remove(Json m) async {
    final me = m['you'] == true;
    if (await askFirst(
      context,
      title: me
          ? context.l10n.leave2(context.l10n.thisOrganization)
          : context.l10n.remove3('${m['name'] ?? m['handle']}'),
      action: me ? context.l10n.leave : context.l10n.remove,
      danger: true,
    )) {
      await change(() => call('member_remove', {'member': m['id']}));
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    if (widget.personal) {
      return [
        ListCard(
          children: [ConsoleEmpty(l10n.yourPersonalOrganization, l10n.itIsYoursAloneAndUses, icon: AppIcons.people)],
        ),
      ];
    }
    final manage = data['role'] == 'owner' || data['role'] == 'admin';
    return [
      ConsoleList(
        title: l10n.people,
        trailing: manage ? PageActions([PageAction(l10n.invite, AppIcons.userRoundPlus, _invite, main: true)]) : null,
        empty: l10n.nothingYet,
        rows: [
          for (final m in asJsonMaps(data['members']))
            ConsoleRow(
              leading: AppAvatar('${m['name'] ?? m['handle']}', size: context.metrics.avatar),
              title: m['you'] == true
                  ? l10n.developerYouName('${m['name'] ?? m['handle']}')
                  : '${m['name'] ?? m['handle']}',
              subtitle: '${atName(m['handle'])} · ${l10n.dataLoose(capitalized('${m['role']}'))}',
              // Being a member is the usual state; only an open invitation is said.
              status: m['status'] == 'active' ? '' : '${m['status'] ?? ''}',
              actions: [
                if (manage && m['role'] != 'owner') ...[
                  RowAction(l10n.role, AppIcons.shieldCheck, () => _role(m)),
                  RowAction(l10n.remove, AppIcons.userRoundMinus, () => _remove(m), danger: true),
                ] else if (m['you'] == true && m['role'] != 'owner')
                  RowAction(l10n.leave, AppIcons.logOut, () => _remove(m), danger: true),
              ],
            ),
        ],
      ),
    ];
  }
}

String _bytes(dynamic v) => formatBytes(asJsonNum(v));
