import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import 'admin_cards.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_widgets.dart';

Widget buildDeveloperPage(AdminPageContentState state) {
    final overview = asJsonMap(state.widget.results['developer.admin_orgs']);
    final totals = asJsonMap(overview['totals']);
    final orgs = asJsonMaps(overview['orgs']);
    final logs = asJsonMaps(
      asJsonMap(state.widget.results['developer.admin_logs'])['logs'],
    );
    final window = integer(totals['windowDays']);
    final q = state.search.text.toLowerCase().trim();
    final shown =
        orgs
            .where(
              (o) =>
                  q.isEmpty ||
                  '${o['name']} ${o['owner']} ${o['id']}'
                      .toLowerCase()
                      .contains(q),
            )
            .toList()
          ..sort((a, b) => asJsonNum(b['spend']).compareTo(asJsonNum(a['spend'])));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 4,
          children: [
            AdminStatCard(
              label: state.context.l10n.organizations,
              value: '${integer(totals['orgs'])}',
              hint:
                  state.context.l10n.activeInDays(integer(totals['active']), window == 0 ? 30 : window),
              icon: AppIcons.building2,
            ),
            AdminStatCard(
              label: state.context.l10n.spend,
              value: money(totals['spend']),
              hint: '${compact(totals['requests'])} requests',
              icon: AppIcons.banknote,
              tone: AppColors.successOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.errors,
              value: compact(totals['errors']),
              hint: state.context.l10n.failedRequests,
              icon: AppIcons.circleAlert,
              tone: integer(totals['errors']) == 0 ? null : AppColors.warningOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.heldInBalances,
              value: money(totals['balances']),
              hint:
                  state.context.l10n.keysComputersRunningStored(integer(totals['keys']), integer(totals['running']), bytes(totals['bytes'])),
              icon: AppIcons.wallet,
            ),
          ],
        ),
        SizedBox(height: state.context.space(18)),
        state.toolbar(
          AdminSearchField(
            controller: state.search,
            hint: state.context.l10n.searchOrganizationOrOwner,
            onChanged: (_) => state.update(() {}),
          ),
          const [],
        ),
        SizedBox(height: state.context.space(12)),
        AdminDataTable(
          empty: state.context.l10n.noOrganizationUsesTheDeveloperApi,
          columns: [
            AdminTableColumn(state.context.l10n.organization, width: 240),
            AdminTableColumn(state.context.l10n.balance, width: 110, align: TextAlign.end),
            AdminTableColumn(state.context.l10n.spend, width: 110, align: TextAlign.end),
            AdminTableColumn(state.context.l10n.requests, width: 110, align: TextAlign.end),
            AdminTableColumn(
              state.context.l10n.keysPeople,
              width: 130,
              align: TextAlign.end,
            ),
            AdminTableColumn(state.context.l10n.lastRequest, width: 150),
            const AdminTableColumn('', width: 90, align: TextAlign.end),
          ],
          rows: [
            for (final o in shown)
              [
                primaryCell(
                  '${o['name']}',
                  '${o['kind'] == 'personal' ? 'personal' : 'team'} · @${o['owner'] ?? '—'}',
                ),
                AdminText(money(o['balance']), textAlign: TextAlign.end),
                AdminText(money(o['spend']), textAlign: TextAlign.end),
                AdminText(
                  '${compact(o['requests'])}${integer(o['errors']) > 0 ? ' (${integer(o['errors'])} failed)' : ''}',
                  textAlign: TextAlign.end,
                ),
                AdminText(
                  '${integer(o['keys'])} · ${integer(o['members'])}',
                  textAlign: TextAlign.end,
                ),
                AdminText(adminDate(o['lastAt'])),
                TextButton(
                  onPressed: () => state.showDeveloperOrg(o),
                  child: AdminText(state.context.l10n.open),
                ),
              ],
          ],
        ),
        SizedBox(height: state.context.space(18)),
        state.developerPlatforms(),
        SizedBox(height: state.context.space(18)),
        AdminSectionCard(
          title: state.context.l10n.latestRequests,
          icon: AppIcons.receiptText,
          padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
          child: state.developerLogs(logs, withOrg: true),
        ),
      ],
    );
  }

Widget buildDeveloperPlatformsPage(AdminPageContentState state) {
    final platforms = asJsonMaps(
      asJsonMap(state.widget.results['developer.admin_platforms'])['platforms'],
    );
    return AdminSectionCard(
      title: state.context.l10n.platforms,
      icon: AppIcons.layers,
      subtitle:
          state.context.l10n.isolatedByDefaultBridgingLetsThat,
      child: platforms.isEmpty
          ? Padding(
              padding: state.context.insets(const EdgeInsets.symmetric(vertical: 8)),
              child: AdminText(state.context.l10n.noPlatformsYet),
            )
          : AdminDataTable(
              empty: state.context.l10n.noPlatformsYet,
              columns: [
                AdminTableColumn(state.context.l10n.platform, width: 220),
                AdminTableColumn(state.context.l10n.slug, width: 140),
                AdminTableColumn(state.context.l10n.mainBuddy, width: 160),
                const AdminTableColumn('', width: 140, align: TextAlign.end),
              ],
              rows: [
                for (final p in platforms)
                  [
                    AdminText('${p['name']}'),
                    AdminText('${p['slug']}',
                        style: const TextStyle(fontFamily: 'monospace')),
                    AdminText(p['mainAccess'] == true ? state.context.l10n.bridged : state.context.l10n.isolated),
                    TextButton(
                      onPressed: () async {
                        await state.widget.onDirectAction(
                          'developer',
                          'admin_platform_access',
                          {
                            'platform': p['id'],
                            'access': p['mainAccess'] != true,
                          },
                        );
                        await state.widget.onRefresh();
                      },
                      child: AdminText(p['mainAccess'] == true
                          ? state.context.l10n.isolate
                          : state.context.l10n.bridgeToBuddy),
                    ),
                  ],
              ],
            ),
    );
  }

Widget buildDeveloperLogs(
  AdminPageContentState state,
    List<Map<String, dynamic>> logs, {
    bool withOrg = false,
  }) => AdminDataTable(
    empty: state.context.l10n.noRequestsYet,
    columns: [
      AdminTableColumn(state.context.l10n.time, width: 150),
      if (withOrg) AdminTableColumn(state.context.l10n.organization, width: 160),
      AdminTableColumn(state.context.l10n.request, width: 260),
      AdminTableColumn(state.context.l10n.model, width: 200),
      AdminTableColumn(state.context.l10n.status, width: 90),
      AdminTableColumn(state.context.l10n.tokens, width: 120, align: TextAlign.end),
      AdminTableColumn(state.context.l10n.cost, width: 90, align: TextAlign.end),
    ],
    rows: [
      for (final l in logs)
        [
          AdminText(adminDate(l['at'])),
          if (withOrg) AdminText('${l['orgName'] ?? l['org'] ?? '—'}'),
          primaryCell(
            '${l['method'] ?? ''} ${l['path'] ?? ''}',
            '${l['keyName'] ?? ''} · ${integer(l['latencyMs'])} ms',
          ),
          primaryCell(
            '${l['model'] ?? '—'}',
            '${l['provider'] ?? ''}${'${l['error'] ?? ''}'.isEmpty ? '' : ' · ${l['error']}'}',
          ),
          AdminStatusPill(
            integer(l['status']) >= 400
                ? 'failed ${integer(l['status'])}'
                : 'ok ${integer(l['status'])}',
          ),
          AdminText(
            '${compact(l['tokensIn'])} / ${compact(l['tokensOut'])}',
            textAlign: TextAlign.end,
          ),
          AdminText(money(l['cost']), textAlign: TextAlign.end),
        ],
    ],
  );

Future<void> buildShowDeveloperOrg(AdminPageContentState state, Map<String, dynamic> org) async {
    dynamic value;
    try {
      value = await state.widget.onDirectAction('developer', 'admin_org', {
        'org': org['id'],
      });
    } catch (_) {
      return; // The console reports the error.
    }
    if (!state.mounted) return;
    final d = asJsonMap(value);
    final total = asJsonMap(asJsonMap(d['usage'])['total']);
    final storage = asJsonMap(d['storage']);
    final settings = asJsonMap(d['settings']);
    await showAppDialog<void>(
      context: state.context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980, maxHeight: 760),
          child: ListView(
            padding: context.insets(const EdgeInsets.all(24)),
            children: [
              Row(
                children: [
                  AdminAvatar(
                    '${org['name']}',
                    size: 44,
                    icon: AppIcons.building2,
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: primaryCell(
                      '${org['name']}',
                      '${org['id']} · @${org['owner']}',
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              SizedBox(height: context.space(16)),
              AdminGrid(
                maxColumns: 4,
                children: [
                  AdminStatCard(
                    label: context.l10n.balance,
                    value: money(asJsonMap(d['org'])['balance']),
                    hint: context.l10n.heldForRunningWork(money(d['held'])),
                    icon: AppIcons.wallet,
                  ),
                  AdminStatCard(
                    label: context.l10n.spend,
                    value: money(total['spend']),
                    hint:
                        context.l10n.requestsFailed(compact(total['requests']), compact(total['errors'])),
                    icon: AppIcons.banknote,
                  ),
                  AdminStatCard(
                    label: context.l10n.monthlyCap,
                    value: asJsonNum(settings['accountMonthlyCap']) > 0
                        ? money(settings['accountMonthlyCap'])
                        : context.l10n.none,
                    hint: context.l10n.thisMonth(money(settings['spentMonth'])),
                    icon: AppIcons.piggyBank,
                  ),
                  AdminStatCard(
                    label: context.l10n.storage,
                    value: bytes(storage['usedBytes']),
                    hint:
                        context.l10n.filesAMonth(integer(storage['files']), money(storage['perMonth'])),
                    icon: AppIcons.cloud,
                  ),
                ],
              ),
              state.heading(context.l10n.keys),
              AdminDataTable(
                empty: context.l10n.noKeys,
                columns: [
                  AdminTableColumn(context.l10n.key, width: 240),
                  AdminTableColumn(context.l10n.status, width: 100),
                  AdminTableColumn(
                    context.l10n.thisMonth2,
                    width: 120,
                    align: TextAlign.end,
                  ),
                  AdminTableColumn(
                    context.l10n.requests,
                    width: 100,
                    align: TextAlign.end,
                  ),
                  AdminTableColumn(context.l10n.lastUsed, width: 150),
                ],
                rows: [
                  for (final k in asJsonMaps(d['keyList']))
                    [
                      primaryCell(
                        '${k['name']}',
                        '${k['prefix']}…${k['last4']}',
                      ),
                      AdminStatusPill('${k['status']}'),
                      AdminText(money(k['spentMonth']), textAlign: TextAlign.end),
                      AdminText(compact(k['requests']), textAlign: TextAlign.end),
                      AdminText(adminDate(k['lastUsedAt'])),
                    ],
                ],
              ),
              state.heading(context.l10n.people),
              AdminDataTable(
                empty: context.l10n.noMembers,
                columns: [
                  AdminTableColumn(context.l10n.person, width: 240),
                  AdminTableColumn(context.l10n.role, width: 120),
                  AdminTableColumn(context.l10n.status, width: 120),
                ],
                rows: [
                  for (final m in asJsonMaps(d['members']))
                    [
                      primaryCell(
                        '${m['name'] ?? m['handle']}',
                        '@${m['handle']}',
                      ),
                      AdminText('${m['role']}'),
                      AdminStatusPill('${m['status']}'),
                    ],
                ],
              ),
              if (asJsonMaps(d['computerList']).isNotEmpty) ...[
                state.heading(context.l10n.computers),
                AdminDataTable(
                  empty: context.l10n.noComputers,
                  columns: [
                    AdminTableColumn(context.l10n.computer, width: 240),
                    AdminTableColumn(context.l10n.status, width: 120),
                    AdminTableColumn(context.l10n.size, width: 160),
                    AdminTableColumn(
                      context.l10n.minutes,
                      width: 100,
                      align: TextAlign.end,
                    ),
                  ],
                  rows: [
                    for (final c in asJsonMaps(d['computerList']))
                      [
                        primaryCell('${c['name']}', '${c['image']}'),
                        AdminStatusPill('${c['status']}'),
                        AdminText(
                          state.context.l10n.vcpuAndMemory(compactDecimal(asJsonNum(asJsonMap(c['spec'])['state.cpu'])), bytes(asJsonNum(asJsonMap(c['spec'])['memoryMb']) * 1024 * 1024)),
                        ),
                        AdminText(
                          compactDecimal(asJsonNum(c['minutes']), decimals: 1),
                          textAlign: TextAlign.end,
                        ),
                      ],
                  ],
                ),
              ],
              state.heading(context.l10n.requests),
              state.developerLogs(asJsonMaps(d['logs'])),
            ],
          ),
        ),
      ),
    );
  }
