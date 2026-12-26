import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_menu.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';
import '../../../shared/widgets/avatar.dart';

Widget agentsPage(AdminPageHostState host) {
  final bots = asJsonMaps(
    asJsonMap(host.widget.results['admin.bots_list'])['bots'],
  ).where((b) => '${b['kind'] ?? 'agent'}' == 'agent').toList();
  final listings = asJsonMaps(
    asJsonMap(host.widget.results['market.catalog'])['listings'],
  );
  final byBot = <String, Map<String, dynamic>>{
    for (final l in listings) '${l['bot_id'] ?? l['bot']}': l,
  };
  String status(Map<String, dynamic> b) =>
      '${byBot['${b['id']}']?['status'] ?? 'unlisted'}';
  final q = host.search.text.trim().toLowerCase();
  final rows = bots.where((b) {
    return (host.filter == 'all' || host.filter == status(b)) &&
        (q.isEmpty ||
            '${b['name']} ${b['handle']} ${b['owner_handle']} ${b['provider']} ${b['model']} ${b['fallback_models']}'
                .toLowerCase()
                .contains(q));
  }).toList();
  int count(String s) => bots.where((b) => status(b) == s).length;
  final models = <String, double>{};
  for (final b in bots) {
    final key = '${b['model'] ?? 'Platform default'}';
    models[key] = (models[key] ?? 0) + 1;
  }
  final palette = adminPalette(host.context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      host.toolbar(
        AdminText(
          host.context.l10n.agentsOnThisNode(bots.length),
          style: TextStyle(
            fontSize: host.context.text.body,
            fontWeight: host.context.weight(700),
          ),
        ),
        [
          OutlinedButton.icon(
            onPressed: () => host.widget.onAction(
              'bots',
              'agent_import_samples',
              const <String, dynamic>{},
            ),
            icon: Icon(AppIcons.download, size: host.context.iconSize(18)),
            label: AdminText(host.context.l10n.importCatalogue),
          ),
          FilledButton.icon(
            onPressed: () =>
                host.widget.onAction('bots', 'bot_create', {'kind': 'agent'}),
            icon: Icon(AppIcons.plus, size: host.context.iconSize(18)),
            label: AdminText(host.context.l10n.addAgent),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      AdminGrid(
        maxColumns: 2,
        minTileWidth: 340,
        children: [
          AdminSectionCard(
            title: host.context.l10n.marketplace,
            icon: AppIcons.store,
            child: AdminDonutPanel(
              size: 132,
              center: '${bots.length}',
              caption: 'agents',
              slices: [
                AdminChartSlice(
                  host.context.l10n.listed,
                  count('approved').toDouble(),
                  AppColors.successOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.inReview,
                  count('pending').toDouble(),
                  AppColors.warningOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.denied,
                  count('denied').toDouble(),
                  AppColors.dangerOf(host.context),
                ),
                AdminChartSlice(
                  host.context.l10n.unlisted,
                  count('unlisted').toDouble(),
                  palette.first,
                ),
              ],
            ),
          ),
          AdminSectionCard(
            title: host.context.l10n.backboneModels,
            icon: AppIcons.brain,
            child: AdminBarList(
              maxItems: 4,
              empty: host.context.l10n.noAgentsYet,
              items: [
                for (final (i, e) in models.entries.indexed)
                  AdminChartSlice(
                    e.key,
                    e.value,
                    palette[(i + 1) % palette.length],
                    display:
                        '${e.value.round()} ${e.value == 1 ? 'agent' : 'agents'}',
                  ),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.searchAgentNameHandleOwnerModel,
        onChanged: (_) => host.update(() {}),
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption('all', host.context.l10n.all, count: bots.length),
          AdminFilterOption(
            'pending',
            host.context.l10n.review,
            count: count('pending'),
            icon: AppIcons.messageSquareText,
          ),
          AdminFilterOption(
            'approved',
            host.context.l10n.listed,
            count: count('approved'),
            icon: AppIcons.store,
          ),
          AdminFilterOption(
            'denied',
            host.context.l10n.denied,
            count: count('denied'),
            icon: AppIcons.blocked,
          ),
          AdminFilterOption(
            'unlisted',
            host.context.l10n.unlisted,
            count: count('unlisted'),
            icon: AppIcons.eyeOff,
          ),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      AdminDataTable(
        empty: bots.isEmpty
            ? host.context.l10n.noAgentsHaveBeenCreatedOn
            : host.context.l10n.noAgentsMatchThisSearchOr,
        columns: [
          AdminTableColumn(host.context.l10n.agent, width: 240),
          AdminTableColumn(host.context.l10n.owner, width: 140),
          AdminTableColumn(host.context.l10n.backbone, width: 200),
          AdminTableColumn(
            host.context.l10n.rate,
            width: 110,
            align: TextAlign.end,
          ),
          AdminTableColumn(host.context.l10n.listing, width: 120),
          AdminTableColumn(
            host.context.l10n.actions,
            width: 220,
            align: TextAlign.end,
          ),
        ],
        rows: [for (final b in rows) agentRow(host, b, byBot['${b['id']}'])],
      ),
    ],
  );
}

List<Widget> agentRow(
  AdminPageHostState host,
  Map<String, dynamic> b,
  Map<String, dynamic>? listing,
) {
  final status = '${listing?['status'] ?? 'unlisted'}';
  final name = '${b['name'] ?? b['handle'] ?? 'Agent'}';
  return [
    host.personCell(
      name,
      '@${b['handle'] ?? shortId(b['id'])}',
      icon: AppIcons.bot,
      avatar: avatarOf(b),
    ),
    AdminText('@${b['owner_handle'] ?? shortId(b['owner_id'])}'),
    primaryCell('${b['model'] ?? 'Default'}', '${b['provider'] ?? 'platform'}'),
    AdminText(
      perMinute(b['per_minute'] ?? asJsonMap(b['cost'])['per_minute']),
      textAlign: TextAlign.end,
    ),
    AdminStatusPill(status == 'approved' ? 'listed' : status),
    Wrap(
      alignment: WrapAlignment.end,
      spacing: host.context.space(4),
      children: [
        IconButton(
          tooltip: host.context.l10n.editAgent,
          onPressed: () => host.widget.onAction('bots', 'bot_edit', {
            'bot': b['id'],
            'name': b['name'],
            'instructions': b['instructions'],
            'provider': b['provider'],
            'model': b['model'],
            'cost':
                b['cost'] ??
                {if (b['per_minute'] != null) 'per_minute': b['per_minute']},
            '_kind': 'agent',
          }),
          icon: Icon(AppIcons.pencil, size: host.context.iconSize(18)),
        ),
        if (status == 'pending') ...[
          IconButton.filledTonal(
            tooltip: host.context.l10n.approveListing,
            onPressed: () => host.widget.onDirectAction('market', 'approve', {
              'listing': listing?['id'],
              'bot': b['id'],
            }),
            icon: Icon(
              AppIcons.check,
              size: host.context.iconSize(18),
              color: AppColors.successOf(host.context),
            ),
          ),
          IconButton(
            tooltip: host.context.l10n.denyListing,
            onPressed: () => host.widget.onAction('market', 'deny', {
              'listing': listing?['id'],
              'bot': b['id'],
              '_name': name,
            }),
            icon: Icon(
              AppIcons.blocked,
              size: host.context.iconSize(18),
              color: AppColors.dangerOf(host.context),
            ),
          ),
        ] else
          IconButton(
            tooltip: status == 'unlisted'
                ? host.context.l10n.listInMarket
                : host.context.l10n.unlist,
            onPressed: () => status == 'unlisted'
                ? host.widget.onAction('market', 'publish', {
                    'bot': b['id'],
                    'type': 'agent',
                    'name': b['name'],
                    'description': b['description'],
                  })
                : host.widget.onDirectAction('market', 'unpublish', {
                    'listing': listing?['id'],
                  }),
            icon: Icon(
              status == 'unlisted' ? AppIcons.store : AppIcons.eyeOff,
              size: host.context.iconSize(18),
            ),
          ),
        AppPopupMenuButton<String>(
          tooltip: host.context.l10n.more,
          onSelected: (_) => host.widget.onAction('bots', 'bot_delete', {
            'bot': b['id'],
            '_name': name,
          }),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: const Icon(AppIcons.trash2),
                title: AdminText(host.context.l10n.deleteAgent),
              ),
            ),
          ],
        ),
      ],
    ),
  ];
}

Widget appsPage(AdminPageHostState host) {
  final bots =
      asJsonMaps(
        asJsonMap(host.widget.results['admin.bots_list'])['bots'],
      ).where((b) {
        final kind = '${b['kind'] ?? ''}';
        return kind == 'tool' || kind == 'mcp';
      }).toList();
  // Servers rooms added from the MCP directory (Glama), shared by every room
  // that has one: who is signed in to each, and whether it has a sign-in app.
  final directory = asJsonMap(host.widget.results['tools.mcp_directory_list']);
  final fromDirectory = asJsonMaps(directory['servers']);
  final listings = asJsonMaps(
    asJsonMap(host.widget.results['market.catalog'])['listings'],
  );
  bool isServer(Map<String, dynamic> b) =>
      '${b['kind']}' == 'mcp' || asJsonMap(b['descriptor']).containsKey('url');
  final q = host.search.text.trim().toLowerCase();
  final rows = bots
      .where(
        (b) =>
            q.isEmpty ||
            '${b['name']} ${b['handle']} ${b['kind']} ${b['url']} ${b['description']}'
                .toLowerCase()
                .contains(q),
      )
      .toList();
  final listedIds = listings
      .where((l) => '${l['status']}' == 'approved')
      .map((l) => '${l['bot_id'] ?? l['bot']}')
      .toSet();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        children: [
          AdminStatCard(
            label: host.context.l10n.apps,
            value: '${bots.length}',
            icon: AppIcons.layoutGrid,
          ),
          AdminStatCard(
            label: host.context.l10n.fromMcpServers,
            value: '${bots.where(isServer).length}',
            icon: AppIcons.hub,
            tone: AppColors.cyanOf(host.context),
          ),
          AdminStatCard(
            label: directory['enabled'] == false
                ? host.context.l10n.mcpDirectoryOff
                : host.context.l10n.fromTheMcpDirectory,
            value: '${fromDirectory.length}',
            icon: AppIcons.search,
            tone: AppColors.cyanOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.inTheCatalog,
            value:
                '${bots.where((b) => listedIds.contains('${b['id']}')).length}',
            icon: AppIcons.store,
            tone: AppColors.successOf(host.context),
            progress: bots.isEmpty
                ? 0
                : bots.where((b) => listedIds.contains('${b['id']}')).length /
                      bots.length,
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.toolbar(
        AdminSearchField(
          controller: host.search,
          hint: host.context.l10n.searchApps,
          onChanged: (_) => host.update(() {}),
        ),
        [
          FilledButton.icon(
            onPressed: () =>
                host.widget.onAction('tools', 'mcp_register', const {}),
            icon: Icon(AppIcons.plus, size: host.context.iconSize(18)),
            label: AdminText(host.context.l10n.addAnApp),
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      appSection(
        host,
        host.context.l10n.apps2(rows.length),
        rows,
        listings,
        isServer,
      ),
    ],
  );
}

Widget appSection(
  AdminPageHostState host,
  String title,
  List<Map<String, dynamic>> rows,
  List<Map<String, dynamic>> listings,
  bool Function(Map<String, dynamic>) isServer,
) {
  return AdminSectionCard(
    title: title,
    icon: AppIcons.layoutGrid,
    padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
    child: rows.isEmpty
        ? AdminEmptyState(
            host.context.l10n.noApps,
            host.search.text.isEmpty
                ? host.context.l10n.peopleAddAppsFromTheMcp
                : host.context.l10n.noAppsMatchYourSearch,
            icon: AppIcons.layoutGrid,
          )
        : Column(
            children: [
              for (final b in rows)
                Builder(
                  builder: (context) {
                    final server = isServer(b);
                    final listing = listings
                        .cast<Map<String, dynamic>?>()
                        .firstWhere(
                          (l) => '${l?['bot_id'] ?? l?['bot']}' == '${b['id']}',
                          orElse: () => null,
                        );
                    final listed =
                        listing != null && '${listing['status']}' != 'unlisted';
                    final name = '${b['name'] ?? b['handle'] ?? b['id']}';
                    return host.adaptiveTile(
                      leading: AppAvatar(
                        name,
                        size: 40,
                        avatar: avatarOf(b),
                        icon: server ? AppIcons.hub : AppIcons.layoutGrid,
                      ),
                      title: AdminText(
                        name,
                        style: TextStyle(fontWeight: context.weight(700)),
                      ),
                      subtitle: AdminText(
                        [
                          server ? context.l10n.mcpServer : 'app',
                          '${b['url'] ?? asJsonMap(b['descriptor'])['url'] ?? ''}',
                          perMinute(
                            b['per_minute'] ??
                                asJsonMap(b['cost'])['per_minute'],
                          ),
                        ].where((v) => v.isNotEmpty && v != '—').join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      actions: [
                        AdminStatusPill(
                          listed ? 'listed' : '${b['status'] ?? 'unlisted'}',
                        ),
                        IconButton(
                          tooltip: context.l10n.edit,
                          onPressed: () => server
                              ? host.widget.onAction('tools', 'mcp_update', {
                                  'bot': b['id'],
                                  'name': b['name'],
                                  'url':
                                      b['url'] ??
                                      asJsonMap(b['descriptor'])['url'],
                                  'auth':
                                      b['auth'] ??
                                      asJsonMap(b['descriptor'])['auth'],
                                })
                              : host.widget.onAction('bots', 'bot_edit', {
                                  'bot': b['id'],
                                  'name': b['name'],
                                  'cost':
                                      b['cost'] ??
                                      {
                                        if (b['per_minute'] != null)
                                          'per_minute': b['per_minute'],
                                      },
                                  '_kind': '${b['kind'] ?? 'tool'}',
                                }),
                          icon: Icon(
                            AppIcons.pencil,
                            size: context.iconSize(18),
                          ),
                        ),
                        if (server)
                          IconButton(
                            tooltip: context.l10n.signInClient,
                            onPressed: () => mcpClient(host, b, name),
                            icon: Icon(
                              AppIcons.keyRound,
                              size: context.iconSize(18),
                            ),
                          ),
                        IconButton(
                          tooltip: listed
                              ? context.l10n.unlist
                              : context.l10n.list,
                          onPressed: () => listed
                              ? host.widget.onDirectAction(
                                  'market',
                                  'unpublish',
                                  {'listing': listing['id']},
                                )
                              : host.widget.onAction('market', 'publish', {
                                  'bot': b['id'],
                                  'type': '${b['kind'] ?? 'tool'}',
                                  'name': b['name'],
                                  'description': b['description'],
                                }),
                          icon: Icon(
                            listed ? AppIcons.eyeOff : AppIcons.store,
                            size: context.iconSize(18),
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.delete2,
                          onPressed: () => host.widget.onAction(
                            server ? 'tools' : 'bots',
                            server ? 'mcp_delete' : 'bot_delete',
                            {'bot': b['id'], '_name': name},
                          ),
                          icon: Icon(
                            AppIcons.trash2,
                            size: context.iconSize(18),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
  );
}

Future<void> mcpClient(
  AdminPageHostState host,
  Map<String, dynamic> server,
  String name,
) async {
  dynamic saved;
  try {
    saved = await host.widget.onDirectAction('tools', 'mcp_oauth_get', {
      'bot': server['id'],
    });
  } catch (_) {
    return; // The console reports the error.
  }
  if (!host.mounted) return;
  final s = asJsonMap(saved);
  final fields = {
    for (final k in const [
      'client_id',
      'client_secret',
      'authorization_endpoint',
      'token_endpoint',
      'scopes',
      'params',
    ])
      k: TextEditingController(
        text: k == 'client_secret' ? '' : '${s[k] ?? ''}',
      ),
  };
  const labels = {
    'client_id': 'Client id',
    'client_secret': 'Client secret',
    'authorization_endpoint': 'Authorization endpoint (optional)',
    'token_endpoint': 'Token endpoint (optional)',
    'scopes': 'Scopes (optional)',
    'params': 'Extra sign-in parameters (optional, name=value&…)',
  };
  final body = await showAppDialog<Map<String, dynamic>>(
    context: host.context,
    builder: (context) => AlertDialog(
      icon: const Icon(AppIcons.keyRound),
      title: AdminText(context.l10n.signInClientFor(name)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminText(context.l10n.forAProviderThatWillNot),
              if (host.widget.oauthRedirectUri.isNotEmpty) ...[
                SizedBox(height: context.space(12)),
                AdminKeyValue(
                  context.l10n.redirectAddress,
                  host.widget.oauthRedirectUri,
                  mono: true,
                ),
              ],
              SizedBox(height: context.space(8)),
              for (final e in fields.entries) ...[
                TextField(
                  controller: e.value,
                  obscureText: e.key == 'client_secret',
                  decoration: InputDecoration(
                    labelText: labels[e.key],
                    hintText:
                        e.key == 'client_secret' && s['has_secret'] == true
                        ? context.l10n.savedTypeANewOneTo
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: context.space(10)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if ('${s['client_id'] ?? ''}'.isNotEmpty)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, {'bot': server['id'], 'client_id': ''}),
            child: AdminText(context.l10n.removeClient),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: AdminText(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'bot': server['id'],
            for (final e in fields.entries)
              if (e.key != 'client_secret' || e.value.text.trim().isNotEmpty)
                e.key: e.value.text.trim(),
          }),
          child: AdminText(context.l10n.save),
        ),
      ],
    ),
  );
  for (final c in fields.values) {
    c.dispose();
  }
  if (body == null) return;
  try {
    await host.widget.onDirectAction('tools', 'mcp_oauth_set', body);
  } catch (_) {
    // The console reports the error.
  }
}
