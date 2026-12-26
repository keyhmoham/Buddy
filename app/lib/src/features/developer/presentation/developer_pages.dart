import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_menu.dart';
import 'developer_format.dart';
import 'developer_parts.dart';

class DeveloperOverview extends Loaded {
  const DeveloperOverview(
      {super.key,
      required super.service,
      required super.org,
      required this.personal,
      required this.role,
      required this.onOrgsChanged});
  final bool personal;
  final String role;
  final Future<void> Function() onOrgsChanged;

  @override
  State<DeveloperOverview> createState() => _OverviewState();
}

class _OverviewState extends LoadedState<DeveloperOverview> {
  @override
  Future<Json> fetch() async {
    final results = await Future.wait([
      call('wallet_get'),
      call('settings_get'),
      call('usage_report', {'days': 30}),
    ]);
    return {'wallet': results[0], 'settings': results[1], 'usage': results[2]};
  }

  Future<void> _fund() async {
    final raw = await ask(context, context.l10n.addFunds, context.l10n.amountInDollars,
        hint: '10', action: context.l10n.add2);
    final usd = double.tryParse('${raw ?? ''}'.trim());
    if (usd == null || usd <= 0) return;
    await change(
        () => call('wallet_fund', {'amount': usdToLedger(usd)}));
  }

  Future<void> _cap() async {
    final settings = asJsonMap(data['settings']);
    final raw = await ask(context, context.l10n.monthlySpendingCap,
        context.l10n.dollarsAMonth0NoCap,
        initial: asJsonNum(settings['accountMonthlyCap']) > 0
            ? compactDecimal(ledgerToUsd(asJsonNum(settings['accountMonthlyCap'])))
            : '');
    if (raw == null) return;
    final usd = double.tryParse(raw.trim().isEmpty ? '0' : raw.trim());
    if (usd == null || usd < 0) return;
    await change(() => call('settings_save', {
          'settings': {...settings, 'accountMonthlyCap': usdToLedger(usd)}
        }));
  }

  Future<void> _rename() async {
    final name = await ask(context, context.l10n.renameOrganization, context.l10n.name);
    if (name == null || name.trim().isEmpty) return;
    try {
      await call('org_rename', {'name': name.trim()});
      await widget.onOrgsChanged();
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  Future<void> _delete() async {
    if (!await confirm(context, context.l10n.deleteThisOrganization,
        context.l10n.itsKeysStopWorkingAndIts,
        action: context.l10n.delete2)) {
      return;
    }
    try {
      await call('org_delete');
      await widget.onOrgsChanged();
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  @override
  Widget content(BuildContext context) {
    final wallet = asJsonMap(data['wallet']);
    final settings = asJsonMap(data['settings']);
    final total = asJsonMap(asJsonMap(data['usage'])['total']);
    final cap = asJsonNum(settings['accountMonthlyCap']);
    final owner = widget.role == 'owner';
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      DeveloperCard(
        title: context.l10n.callingTheApi,
        icon: AppIcons.link,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (kDeveloperApiBase.isNotEmpty) ...[
            Row(children: [
              Expanded(
                  child: SelectableText(kDeveloperApiBase,
                      style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: context.text.label,
                          color: Theme.of(context).colorScheme.onSurface))),
              IconButton(
                  tooltip: context.l10n.copyBaseUrl,
                  onPressed: () => Clipboard.setData(
                      const ClipboardData(text: kDeveloperApiBase)),
                  icon: Icon(AppIcons.copy, size: context.iconSize(18))),
            ]),
            SizedBox(height: context.space(AppSpacing.xs)),
          ],
          Text(
              context.l10n.modelsOpenAiCompatibleCalls(kDeveloperApiBase.isEmpty ? context.l10n.onYourNodesDeveloperHost : ''),
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.35)),
          SizedBox(height: context.space(AppSpacing.sm)),
          Text(
              context.l10n.platformPostV1PlatformNamespaceAction,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.35)),
        ]),
      ),
      DeveloperCard(
        title: context.l10n.money,
        icon: AppIcons.wallet,
        trailing: Wrap(spacing: context.space(8), children: [
          if (!widget.personal)
            FilledButton.tonalIcon(
                onPressed: _fund,
                icon: Icon(AppIcons.plus, size: context.iconSize(18)),
                label: Text(context.l10n.addFunds)),
          OutlinedButton(onPressed: _cap, child: Text(context.l10n.monthlyCap)),
        ]),
        child: Wrap(spacing: context.space(24), runSpacing: context.space(16), children: [
          Figure(context.l10n.balance, usd(wallet['balance']),
              hint: widget.personal ? context.l10n.yourOwnWallet : context.l10n.thisOrganization),
          Figure(context.l10n.thisMonth2, usd(settings['spentMonth']),
              hint: cap > 0 ? context.l10n.ofACap(usd(cap)) : context.l10n.noCap),
          Figure(context.l10n.last30Days, usd(total['spend']),
              hint:
                  context.l10n.requestsFailed2(count(total['requests']), count(total['errors']))),
        ]),
      ),
      if (asJsonMaps(wallet['entries']).isNotEmpty)
        DeveloperCard(
          title: context.l10n.recentMovements,
          child: Column(children: [
            for (final e in asJsonMaps(wallet['entries']).take(10))
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('${e['description']}'),
                subtitle: Text(developerDate(e['at'])),
                trailing: Text(usd(e['amount']),
                    style: TextStyle(fontWeight: context.weight(700))),
              ),
          ]),
        ),
      if (!widget.personal && owner)
        DeveloperCard(
          title: context.l10n.organization,
          child: Wrap(spacing: context.space(8), children: [
            OutlinedButton(onPressed: _rename, child: Text(context.l10n.rename)),
            OutlinedButton(
                onPressed: _delete, child: Text(context.l10n.deleteOrganization)),
          ]),
        ),
    ]);
  }
}

class Usage extends Loaded {
  const Usage({super.key, required super.service, required super.org});
  @override
  State<Usage> createState() => _UsageState();
}

class _UsageState extends LoadedState<Usage> {
  int days = 30;

  @override
  Future<Json> fetch() => call('usage_report',
      {'days': days, 'tz': DateTime.now().timeZoneOffset.inMinutes});

  Widget _rows(String title, List<Json> rows) => DeveloperCard(
        title: title,
        child: rows.isEmpty
            ? empty(context, context.l10n.nothingYet)
            : Column(children: [
                for (final r in rows)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${r['name']}'),
                    subtitle: Text(
                        context.l10n.requestsTokens(count(r['requests']), count(r['tokens']))),
                    trailing: Text(usd(r['spend']),
                        style: TextStyle(fontWeight: context.weight(700))),
                  ),
              ]),
      );

  @override
  Widget content(BuildContext context) {
    final total = asJsonMap(data['total']);
    final points = asJsonMaps(data['days']);
    final top = points.fold<double>(0, (m, p) => asJsonNum(p['spend']) > m ? asJsonNum(p['spend']) : m);
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      Wrap(spacing: context.space(8), children: [
        for (final d in const [7, 30, 90])
          ChoiceChip(
              label: Text('$d days'),
              selected: days == d,
              onSelected: (_) {
                setState(() => days = d);
                reload();
              }),
      ]),
      SizedBox(height: context.space(12)),
      DeveloperCard(
        title: context.l10n.lastDays(days),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: context.space(24), runSpacing: context.space(16), children: [
            Figure(context.l10n.spend, usd(total['spend'])),
            Figure(context.l10n.requests, count(total['requests']),
                hint: '${count(total['errors'])} failed'),
            Figure(context.l10n.tokens,
                '${count(total['tokensIn'])} / ${count(total['tokensOut'])}',
                hint: context.l10n.inOut),
          ]),
          if (points.isNotEmpty) ...[
            SizedBox(height: context.space(16)),
            SizedBox(
              height: 80,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final p in points)
                  Expanded(
                    child: Tooltip(
                      message: '${p['day']}: ${usd(p['spend'])}',
                      child: Container(
                        margin: context.insets(const EdgeInsets.symmetric(horizontal: 1)),
                        height: top == 0 ? 2 : 2 + 76 * asJsonNum(p['spend']) / top,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
              ]),
            ),
          ],
        ]),
      ),
      _rows(context.l10n.byModel, asJsonMaps(data['byModel'])),
      _rows(context.l10n.byKey, asJsonMaps(data['byKey'])),
      _rows(context.l10n.byService, asJsonMaps(data['byService'])),
    ]);
  }
}

class Logs extends Loaded {
  const Logs({super.key, required super.service, required super.org});
  @override
  State<Logs> createState() => _LogsState();
}

class _LogsState extends LoadedState<Logs> {
  String status = '';
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Future<Json> fetch() => call('logs_list', {
        'limit': 100,
        'filter': {'status': status, 'query': query.text.trim()},
      });

  void _open(Json l) {
    String pretty(dynamic v) =>
        v == null ? '—' : const JsonEncoder.withIndent('  ').convert(v);
    showAppDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${l['method']} ${l['path']}'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: SelectableText(
                '${context.l10n.logStatusLine('${l['status']}', '${l['latencyMs']}', usd(l['cost']))}\n'
                '${context.l10n.logModelLine('${l['model'] ?? '—'}', l['requestedModel'] != null && l['requestedModel'] != l['model'] ? context.l10n.logAskedFor('${l['requestedModel']}') : '')}\n'
                '${context.l10n.logKeyLine('${l['keyName']}', developerDate(l['at']))}\n'
                '${'${l['error'] ?? ''}'.isEmpty ? '' : '${context.l10n.logErrorLine('${l['error']}')}\n'}'
                '\n${context.l10n.logRequestTitle}\n${pretty(l['request'])}\n\n${context.l10n.logResponseTitle}\n${pretty(l['response'])}',
                style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.close)),
        ],
      ),
    );
  }

  @override
  Widget content(BuildContext context) {
    final logs = asJsonMaps(data['logs']);
    final scheme = Theme.of(context).colorScheme;
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: query,
            onSubmitted: (_) => reload(),
            decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search),
                hintText: context.l10n.searchPathModelOrKey),
          ),
        ),
        SizedBox(width: context.space(8)),
        DropdownButton<String>(
          value: status,
          onChanged: (v) {
            setState(() => status = v ?? '');
            reload();
          },
          items: [
            DropdownMenuItem(value: '', child: Text(context.l10n.all)),
            DropdownMenuItem(value: 'success', child: Text(context.l10n.succeeded)),
            DropdownMenuItem(value: 'error', child: Text(context.l10n.failed)),
          ],
        ),
      ]),
      SizedBox(height: context.space(12)),
      if (logs.isEmpty) empty(context, context.l10n.noRequestsYet),
      for (final l in logs)
        ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => _open(l),
          leading: Icon(
              asJsonNum(l['status']) >= 400
                  ? AppIcons.circleAlert
                  : AppIcons.circleCheck,
              color: asJsonNum(l['status']) >= 400 ? scheme.error : scheme.primary),
          title: Text('${l['method']} ${l['path']}'),
          subtitle: Text(
              context.l10n.ms(developerDate(l['at']), "${l['model'] ?? '—'}", "${l['keyName']}", "${l['latencyMs']}")),
          trailing: Text(usd(l['cost'])),
        ),
    ]);
  }
}

class Storage extends Loaded {
  const Storage({super.key, required super.service, required super.org});
  @override
  State<Storage> createState() => _StorageState();
}

class _StorageState extends LoadedState<Storage> {
  @override
  Future<Json> fetch() async {
    final results = await Future.wait([call('storage_info'), call('files_list')]);
    return {'info': results[0], 'files': results[1]['files']};
  }

  static String bytes(dynamic v) {
    var n = asJsonNum(v);
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var u = 0;
    while (n >= 1024 && u < units.length - 1) {
      n /= 1024;
      u++;
    }
    return '${n.toStringAsFixed(u == 0 ? 0 : 1)} ${units[u]}';
  }

  @override
  Widget content(BuildContext context) {
    final info = asJsonMap(data['info']);
    final files = asJsonMaps(data['files']);
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      DeveloperCard(
        title: context.l10n.storage,
        child: Wrap(spacing: context.space(24), runSpacing: context.space(16), children: [
          Figure(context.l10n.stored, bytes(info['usedBytes']),
              hint: '${count(info['files'])} files'),
          Figure(context.l10n.aMonth, usd(info['perMonth']),
              hint: context.l10n.perGb(usd(info['priceGbMonth']))),
          Figure(context.l10n.largestFile, bytes(info['maxFileBytes'])),
        ]),
      ),
      DeveloperCard(
        title: context.l10n.files,
        child: files.isEmpty
            ? empty(context,
                context.l10n.filesYourCodeUploadsThroughThe)
            : Column(children: [
                for (final f in files)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.file),
                    title: Text('${f['name']}'),
                    subtitle: Text(
                        '${bytes(f['size'])} · ${f['mime']} · ${developerDate(f['createdAt'])}'),
                    trailing: IconButton(
                        tooltip: context.l10n.deleteFile,
                        onPressed: () async {
                          if (await confirm(context, context.l10n.delete("${f['name']}"),
                              context.l10n.theFileIsRemovedForGood,
                              action: context.l10n.delete2)) {
                            await change(
                                () => call('file_delete', {'id': f['id']}));
                          }
                        },
                        icon: const Icon(AppIcons.trash2)),
                  ),
              ]),
      ),
    ]);
  }
}

class Team extends Loaded {
  const Team(
      {super.key,
      required super.service,
      required super.org,
      required this.personal});
  final bool personal;
  @override
  State<Team> createState() => _TeamState();
}

class _TeamState extends LoadedState<Team> {
  static const roles = ['admin', 'developer', 'viewer'];

  @override
  Future<Json> fetch() async =>
      widget.personal ? const {} : await call('members_list');

  Future<void> _invite() async {
    final handle = await ask(context, context.l10n.inviteSomeone, context.l10n.username,
        hint: 'ada', action: context.l10n.next);
    if (handle == null || handle.trim().isEmpty || !mounted) return;
    final role = await showAppDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.joinsAs(handle.trim().replaceFirst('@', ''))),
        children: [
          for (final r in roles)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, r), child: Text(r)),
        ],
      ),
    );
    if (role == null) return;
    await change(() => call('member_invite',
        {'handle': handle.trim().replaceFirst('@', ''), 'role': role}));
  }

  @override
  Widget content(BuildContext context) {
    if (widget.personal) {
      return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
        DeveloperCard(
          title: context.l10n.yourPersonalOrganization,
          child: empty(context,
              context.l10n.itIsYoursAloneAndUses),
        ),
      ]);
    }
    final members = asJsonMaps(data['members']);
    final manage = data['role'] == 'owner' || data['role'] == 'admin';
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      DeveloperCard(
        title: context.l10n.people,
        trailing: manage
            ? FilledButton.icon(
                onPressed: _invite,
                icon: Icon(AppIcons.userRoundPlus, size: context.iconSize(18)),
                label: Text(context.l10n.invite))
            : null,
        child: Column(children: [
          for (final m in members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(AppIcons.person),
              title: Text('${m['name'] ?? m['handle']}${m['you'] == true ? ' (you)' : ''}'),
              subtitle: Text('@${m['handle']} · ${m['role']} · ${m['status']}'),
              trailing: manage && m['role'] != 'owner'
                  ? AppPopupMenuButton<String>(
                      tooltip: context.l10n.memberOptions,
                      onSelected: (v) => change(() => v == 'remove'
                          ? call('member_remove', {'member': m['id']})
                          : call('member_role', {'member': m['id'], 'role': v})),
                      itemBuilder: (_) => [
                        for (final r in roles)
                          if (r != m['role'])
                            PopupMenuItem(value: r, child: Text(context.l10n.make(r))),
                        PopupMenuItem(
                            value: 'remove', child: Text(context.l10n.remove)),
                      ],
                    )
                  : m['you'] == true && m['role'] != 'owner'
                      ? TextButton(
                          onPressed: () => change(
                              () => call('member_remove', {'member': m['id']})),
                          child: Text(context.l10n.leave))
                      : null,
            ),
        ]),
      ),
    ]);
  }
}
