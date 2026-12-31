import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../data/admin_reads.dart';
import 'admin_detail.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';

Widget developerPage(AdminPageHostState host) {
  final overview = asJsonMap(host.widget.results['developer.admin_orgs']);
  final totals = asJsonMap(overview['totals']);
  final orgs = asJsonMaps(overview['orgs']);
  final logs = asJsonMaps(asJsonMap(host.widget.results['developer.admin_logs'])['logs']);
  final window = integer(totals['windowDays']);
  final q = host.search.text.toLowerCase().trim();
  final shown =
      orgs.where((o) => q.isEmpty || '${o['name']} ${o['owner']} ${o['id']}'.toLowerCase().contains(q)).toList()
        ..sort((a, b) => asJsonNum(b['spend']).compareTo(asJsonNum(a['spend'])));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        maxColumns: 4,
        children: [
          ConsoleFigure(
            label: host.context.l10n.organizations,
            value: '${integer(totals['orgs'])}',
            hint: host.context.l10n.activeInDays(integer(totals['active']), window == 0 ? 30 : window),
            icon: AppIcons.building2,
          ),
          ConsoleFigure(
            label: host.context.l10n.spend,
            value: money(totals['spend']),
            hint: '${compact(totals['requests'])} requests',
            icon: AppIcons.banknote,
            tone: AppColors.successOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.errors,
            value: compact(totals['errors']),
            hint: host.context.l10n.failedRequests,
            icon: AppIcons.circleAlert,
            tone: integer(totals['errors']) == 0 ? null : AppColors.warningOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.heldInBalances,
            value: money(totals['balances']),
            hint: host.context.l10n.keysComputersRunningStored(
              integer(totals['keys']),
              integer(totals['running']),
              bytes(totals['bytes']),
            ),
            icon: AppIcons.wallet,
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(host.context.l10n.searchOrganizationOrOwner),
      SizedBox(height: host.context.space(12)),
      ConsoleTable(
        empty: host.context.l10n.noOrganizationUsesTheDeveloperApi,
        columns: [
          ConsoleColumn(host.context.l10n.organization, width: 240),
          ConsoleColumn(host.context.l10n.balance, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.spend, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.requests, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.keysPeople, width: 130, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.lastRequest, width: 150),
          const ConsoleColumn('', width: 90, align: TextAlign.end),
        ],
        rows: [
          for (final o in shown)
            [
              primaryCell(
                '${o['name']}',
                '${o['kind'] == 'personal' ? 'personal' : 'team'} · ${atName(o['owner'] ?? '—')}',
              ),
              ConsoleText(money(o['balance']), textAlign: TextAlign.end),
              ConsoleText(money(o['spend']), textAlign: TextAlign.end),
              ConsoleText(
                '${compact(o['requests'])}${integer(o['errors']) > 0 ? ' (${integer(o['errors'])} failed)' : ''}',
                textAlign: TextAlign.end,
              ),
              ConsoleText('${integer(o['keys'])} · ${integer(o['members'])}', textAlign: TextAlign.end),
              ConsoleText(adminDate(o['lastAt'])),
              RowButton(
                onPressed: () =>
                    unawaited(AppRoutes.current.open(host.context, AppPaths.adminOrg('${o['id']}'), known: o)),
                label: host.context.l10n.open,
              ),
            ],
        ],
      ),
      SizedBox(height: host.context.space(18)),
      developerPlatformsPage(host),
      SizedBox(height: host.context.space(18)),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [ConsoleTitle(host.context.l10n.latestRequests), developerLogs(host.context, logs, withOrg: true)],
      ),
    ],
  );
}

Widget developerPlatformsPage(AdminPageHostState host) {
  final platforms = asJsonMaps(asJsonMap(host.widget.results['developer.admin_platforms'])['platforms']);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ConsoleTitle(host.context.l10n.platforms, subtitle: host.context.l10n.isolatedByDefaultBridgingLetsThat),
      ConsoleTable(
        empty: host.context.l10n.noPlatformsYet,
        columns: [
          ConsoleColumn(host.context.l10n.platform, width: 220),
          ConsoleColumn(host.context.l10n.slug, width: 140),
          ConsoleColumn(host.context.l10n.mainTooti, width: 160),
          const ConsoleColumn('', width: 140, align: TextAlign.end),
        ],
        rows: [
          for (final p in platforms)
            [
              ConsoleText('${p['name']}'),
              ConsoleText('${p['slug']}', style: const TextStyle(fontFamily: 'monospace')),
              ConsoleText(p['mainAccess'] == true ? host.context.l10n.bridged : host.context.l10n.isolated),
              RowButton(
                onPressed: () async {
                  await host.widget.onDirectAction('developer', 'admin_platform_access', {
                    'platform': p['id'],
                    'access': p['mainAccess'] != true,
                  });
                  await host.widget.onRefresh();
                },
                label: p['mainAccess'] == true ? host.context.l10n.isolate : host.context.l10n.bridgeToTooti,
              ),
            ],
        ],
      ),
    ],
  );
}

Widget developerLogs(BuildContext context, List<Map<String, dynamic>> logs, {bool withOrg = false}) => ConsoleTable(
  empty: context.l10n.noRequestsYet,
  columns: [
    ConsoleColumn(context.l10n.time, width: 150),
    if (withOrg) ConsoleColumn(context.l10n.organization, width: 160),
    ConsoleColumn(context.l10n.request, width: 260),
    ConsoleColumn(context.l10n.model, width: 200),
    ConsoleColumn(context.l10n.status, width: 90),
    ConsoleColumn(context.l10n.tokens, width: 120, align: TextAlign.end),
    ConsoleColumn(context.l10n.cost, width: 90, align: TextAlign.end),
  ],
  rows: [
    for (final l in logs)
      [
        ConsoleText(adminDate(l['at'])),
        if (withOrg) ConsoleText('${l['orgName'] ?? l['org'] ?? '—'}'),
        primaryCell('${l['method'] ?? ''} ${l['path'] ?? ''}', '${l['keyName'] ?? ''} · ${integer(l['latencyMs'])} ms'),
        primaryCell(
          '${l['model'] ?? '—'}',
          '${l['provider'] ?? ''}${'${l['error'] ?? ''}'.isEmpty ? '' : ' · ${l['error']}'}',
        ),
        ConsoleStatus(integer(l['status']) >= 400 ? 'failed ${integer(l['status'])}' : 'ok ${integer(l['status'])}'),
        ConsoleText('${compact(l['tokensIn'])} / ${compact(l['tokensOut'])}', textAlign: TextAlign.end),
        ConsoleText(money(l['cost']), textAlign: TextAlign.end),
      ],
  ],
);

/// One organization of the developer API, for the node's administrators.
class DeveloperOrgPage extends ConsumerWidget {
  const DeveloperOrgPage({super.key, required this.id, this.known = const {}});
  final String id;

  /// What the list knew of it.
  final Map<String, dynamic> known;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(adminOrgProvider(id));
    final d = read.value ?? const <String, dynamic>{};
    if (d.isEmpty && !read.isLoading) {
      return DetailGone(error: read.error, onRetry: () => ref.invalidate(adminOrgProvider(id)));
    }
    final org = {...known, ...asJsonMap(d['org'])};
    final total = asJsonMap(asJsonMap(d['usage'])['total']);
    final storage = asJsonMap(d['storage']);
    final settings = asJsonMap(d['settings']);
    return Material(
      color: context.surfaceColor(SurfaceRole.page),
      child: SafeArea(
        child: PanelScaffold(
          header: PanelHeader(
            title: '${org['name'] ?? ''}',
            subtitle: [id, if (org['owner'] != null) atName(org['owner'])].join(' · '),
            onClose: () => Navigator.pop(context),
          ),
          body: d.isEmpty
              ? const SkeletonPage()
              : ListView(
                  padding: context.insets(const EdgeInsets.only(bottom: 24)),
                  children: [
                    ConsoleGrid(
                      maxColumns: 4,
                      children: [
                        ConsoleFigure(
                          label: context.l10n.balance,
                          value: money(asJsonMap(d['org'])['balance']),
                          hint: context.l10n.heldForRunningWork(money(d['held'])),
                          icon: AppIcons.wallet,
                        ),
                        ConsoleFigure(
                          label: context.l10n.spend,
                          value: money(total['spend']),
                          hint: context.l10n.requestsFailed(compact(total['requests']), compact(total['errors'])),
                          icon: AppIcons.banknote,
                        ),
                        ConsoleFigure(
                          label: context.l10n.monthlyCap,
                          value: asJsonNum(settings['accountMonthlyCap']) > 0
                              ? money(settings['accountMonthlyCap'])
                              : context.l10n.none,
                          hint: context.l10n.thisMonth(money(settings['spentMonth'])),
                          icon: AppIcons.piggyBank,
                        ),
                        ConsoleFigure(
                          label: context.l10n.storage,
                          value: bytes(storage['usedBytes']),
                          hint: context.l10n.filesAMonth(integer(storage['files']), money(storage['perMonth'])),
                          icon: AppIcons.cloud,
                        ),
                      ],
                    ),
                    ConsoleTitle(context.l10n.keys),
                    ConsoleTable(
                      empty: context.l10n.noKeys,
                      columns: [
                        ConsoleColumn(context.l10n.key, width: 240),
                        ConsoleColumn(context.l10n.status, width: 100),
                        ConsoleColumn(context.l10n.thisMonth2, width: 120, align: TextAlign.end),
                        ConsoleColumn(context.l10n.requests, width: 100, align: TextAlign.end),
                        ConsoleColumn(context.l10n.lastUsed, width: 150),
                      ],
                      rows: [
                        for (final k in asJsonMaps(d['keyList']))
                          [
                            primaryCell('${k['name']}', '${k['prefix']}…${k['last4']}'),
                            ConsoleStatus('${k['status']}'),
                            ConsoleText(money(k['spentMonth']), textAlign: TextAlign.end),
                            ConsoleText(compact(k['requests']), textAlign: TextAlign.end),
                            ConsoleText(adminDate(k['lastUsedAt'])),
                          ],
                      ],
                    ),
                    ConsoleTitle(context.l10n.people),
                    ConsoleTable(
                      empty: context.l10n.noMembers,
                      columns: [
                        ConsoleColumn(context.l10n.person, width: 240),
                        ConsoleColumn(context.l10n.role, width: 120),
                        ConsoleColumn(context.l10n.status, width: 120),
                      ],
                      rows: [
                        for (final m in asJsonMaps(d['members']))
                          [
                            primaryCell('${m['name'] ?? m['handle']}', atName(m['handle'])),
                            ConsoleText('${m['role']}'),
                            ConsoleStatus('${m['status']}'),
                          ],
                      ],
                    ),
                    if (asJsonMaps(d['computerList']).isNotEmpty) ...[
                      SizedBox(height: context.space(20)),
                      ConsoleTitle(context.l10n.computers),
                      ConsoleTable(
                        empty: context.l10n.noComputers,
                        columns: [
                          ConsoleColumn(context.l10n.computer, width: 240),
                          ConsoleColumn(context.l10n.status, width: 120),
                          ConsoleColumn(context.l10n.size, width: 160),
                          ConsoleColumn(context.l10n.minutes, width: 100, align: TextAlign.end),
                        ],
                        rows: [
                          for (final c in asJsonMaps(d['computerList']))
                            [
                              primaryCell('${c['name']}', '${c['image']}'),
                              ConsoleStatus('${c['status']}'),
                              ConsoleText(
                                context.l10n.vcpuAndMemory(
                                  compactDecimal(asJsonNum(asJsonMap(c['spec'])['host.cpu'])),
                                  bytes(asJsonNum(asJsonMap(c['spec'])['memoryMb']) * 1024 * 1024),
                                ),
                              ),
                              ConsoleText(
                                compactDecimal(asJsonNum(c['minutes']), decimals: 1),
                                textAlign: TextAlign.end,
                              ),
                            ],
                        ],
                      ),
                    ],
                    ConsoleTitle(context.l10n.requests),
                    developerLogs(context, asJsonMaps(d['logs'])),
                  ],
                ),
        ),
      ),
    );
  }
}
