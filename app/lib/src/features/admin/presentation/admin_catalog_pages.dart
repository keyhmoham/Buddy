import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';

Widget agentsPage(AdminPageHostState host) {
  final bots = asJsonMaps(
    asJsonMap(host.widget.results['admin.bots_list'])['bots'],
  ).where((b) => '${b['kind'] ?? 'agent'}' == 'agent').toList();
  final listings = asJsonMaps(asJsonMap(host.widget.results['market.catalog'])['listings']);
  final byBot = <String, Map<String, dynamic>>{for (final l in listings) '${l['bot_id'] ?? l['bot']}': l};
  String status(Map<String, dynamic> b) => '${byBot['${b['id']}']?['status'] ?? 'unlisted'}';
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
  final palette = chartPalette(host.context);
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.marketplace,
          child: DonutPanel(
            size: 132,
            center: '${bots.length}',
            caption: 'agents',
            slices: [
              ChartSlice(host.context.l10n.listed, count('approved').toDouble(), AppColors.successOf(host.context)),
              ChartSlice(host.context.l10n.inReview, count('pending').toDouble(), AppColors.warningOf(host.context)),
              ChartSlice(host.context.l10n.denied, count('denied').toDouble(), AppColors.dangerOf(host.context)),
              ChartSlice(host.context.l10n.unlisted, count('unlisted').toDouble(), palette.first),
            ],
          ),
        ),
        ConsoleSection(
          title: host.context.l10n.backboneModels,
          child: BarList(
            maxItems: 4,
            empty: host.context.l10n.noAgentsYet,
            items: [
              for (final (i, e) in models.entries.indexed)
                ChartSlice(
                  e.key,
                  e.value,
                  palette[(i + 1) % palette.length],
                  display: '${e.value.round()} ${e.value == 1 ? 'agent' : 'agents'}',
                ),
            ],
          ),
        ),
      ],
    ),
    children: [
      host.searchBar(
        host.context.l10n.searchAgentNameHandleOwnerModel,
        actions: [
          PageAction(
            host.context.l10n.importCatalogue,
            AppIcons.download,
            () => host.widget.onAction('bots', 'agent_import_samples', const <String, dynamic>{}),
          ),
          PageAction(
            host.context.l10n.addAgent,
            AppIcons.plus,
            () => host.widget.onAction('bots', 'bot_create', {'kind': 'agent'}),
            main: true,
          ),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.all, count: bots.length),
          ConsoleFilter('pending', host.context.l10n.review, count: count('pending'), icon: AppIcons.messageSquareText),
          ConsoleFilter('approved', host.context.l10n.listed, count: count('approved'), icon: AppIcons.store),
          ConsoleFilter('denied', host.context.l10n.denied, count: count('denied'), icon: AppIcons.blocked),
          ConsoleFilter('unlisted', host.context.l10n.unlisted, count: count('unlisted'), icon: AppIcons.eyeOff),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: bots.isEmpty ? host.context.l10n.noAgentsHaveBeenCreatedOn : host.context.l10n.noAgentsMatchThisSearchOr,
        columns: [
          ConsoleColumn(host.context.l10n.agent, width: 240),
          ConsoleColumn(host.context.l10n.owner, width: 140),
          ConsoleColumn(host.context.l10n.backbone, width: 200),
          ConsoleColumn(host.context.l10n.rate, width: 110, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.listing, width: 120),
          ConsoleColumn(host.context.l10n.actions, width: 172, align: TextAlign.end),
        ],
        rows: [for (final b in rows) agentRow(host, b, byBot['${b['id']}'])],
      ),
    ],
  );
}

List<Widget> agentRow(AdminPageHostState host, Map<String, dynamic> b, Map<String, dynamic>? listing) {
  final status = '${listing?['status'] ?? 'unlisted'}';
  final name = '${b['name'] ?? b['handle'] ?? 'Agent'}';
  return [
    host.personCell(name, atName(b['handle'] ?? shortId(b['id'])), avatar: avatarOf(b), agentId: '${b['id'] ?? ''}', accountId: '${b['account_id'] ?? ''}'),
    ConsoleText(atName(b['owner_handle'] ?? shortId(b['owner_id']))),
    primaryCell('${b['model'] ?? 'Default'}', '${b['provider'] ?? 'platform'}'),
    ConsoleText(perMinute(b['per_minute'] ?? asJsonMap(b['cost'])['per_minute']), textAlign: TextAlign.end),
    ConsoleStatus(status == 'approved' ? 'listed' : status),
    RowActions([
      RowAction(
        host.context.l10n.editAgent,
        AppIcons.pencil,
        () => host.widget.onAction('bots', 'bot_edit', {
          'bot': b['id'],
          'name': b['name'],
          'instructions': b['instructions'],
          'provider': b['provider'],
          'model': b['model'],
          'cost': b['cost'] ?? {if (b['per_minute'] != null) 'per_minute': b['per_minute']},
          '_kind': 'agent',
        }),
      ),
      if (status == 'pending') ...[
        RowAction(
          host.context.l10n.approveListing,
          AppIcons.check,
          () => host.widget.onDirectAction('market', 'approve', {'listing': listing?['id'], 'bot': b['id']}),
          first: true,
        ),
        RowAction(
          host.context.l10n.denyListing,
          AppIcons.blocked,
          () => host.widget.onAction('market', 'deny', {'listing': listing?['id'], 'bot': b['id'], '_name': name}),
          danger: true,
        ),
      ] else
        RowAction(
          status == 'unlisted' ? host.context.l10n.listInMarket : host.context.l10n.unlist,
          status == 'unlisted' ? AppIcons.store : AppIcons.eyeOff,
          () => status == 'unlisted'
              ? host.widget.onAction('market', 'publish', {
                  'bot': b['id'],
                  'type': 'agent',
                  'name': b['name'],
                  'description': b['description'],
                })
              : host.widget.onDirectAction('market', 'unpublish', {'listing': listing?['id']}),
        ),
      RowAction(
        host.context.l10n.deleteAgent,
        AppIcons.trash2,
        () => host.widget.onAction('bots', 'bot_delete', {'bot': b['id'], '_name': name}),
        danger: true,
      ),
    ]),
  ];
}

Widget appsPage(AdminPageHostState host) {
  final bots = asJsonMaps(asJsonMap(host.widget.results['admin.bots_list'])['bots']).where((b) {
    final kind = '${b['kind'] ?? ''}';
    // A space's sandbox computer is not an app (older nodes send no flag).
    final sandbox = b['sandbox'] == true || '${b['name'] ?? ''}'.startsWith('sbx-');
    return !sandbox && (kind == 'tool' || kind == 'mcp');
  }).toList();
  // Servers rooms added from the MCP directory (Glama), shared by every room
  // that has one: who is signed in to each, and whether it has a sign-in app.
  final directory = asJsonMap(host.widget.results['tools.mcp_directory_list']);
  final fromDirectory = asJsonMaps(directory['servers']);
  final listings = asJsonMaps(asJsonMap(host.widget.results['market.catalog'])['listings']);
  bool isServer(Map<String, dynamic> b) => '${b['kind']}' == 'mcp' || asJsonMap(b['descriptor']).containsKey('url');
  final q = host.search.text.trim().toLowerCase();
  final rows = bots
      .where(
        (b) =>
            q.isEmpty ||
            '${b['name']} ${b['handle']} ${b['kind']} ${b['url']} ${b['description']}'.toLowerCase().contains(q),
      )
      .toList();
  final listedIds = listings
      .where((l) => '${l['status']}' == 'approved')
      .map((l) => '${l['bot_id'] ?? l['bot']}')
      .toSet();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        children: [
          ConsoleFigure(label: host.context.l10n.apps, value: '${bots.length}', icon: AppIcons.layoutGrid),
          ConsoleFigure(
            label: host.context.l10n.fromMcpServers,
            value: '${bots.where(isServer).length}',
            icon: AppIcons.hub,
            tone: AppColors.cyanOf(host.context),
          ),
          ConsoleFigure(
            label: directory['enabled'] == false
                ? host.context.l10n.mcpDirectoryOff
                : host.context.l10n.fromTheMcpDirectory,
            value: '${fromDirectory.length}',
            icon: AppIcons.search,
            tone: AppColors.cyanOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.inTheCatalog,
            value: '${bots.where((b) => listedIds.contains('${b['id']}')).length}',
            icon: AppIcons.store,
            tone: AppColors.successOf(host.context),
            progress: bots.isEmpty ? 0 : bots.where((b) => listedIds.contains('${b['id']}')).length / bots.length,
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(
        host.context.l10n.searchApps,
        actions: [
          PageAction(
            host.context.l10n.addAnApp,
            AppIcons.plus,
            () => host.widget.onAction('tools', 'mcp_register', const {}),
            main: true,
          ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      appSection(host, host.context.l10n.apps2(rows.length), rows, listings, isServer),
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
  return ConsoleList(
    title: title,
    rows: [
      for (final b in rows)
        Builder(
          builder: (context) {
            final server = isServer(b);
            final listing = listings.cast<Map<String, dynamic>?>().firstWhere(
              (l) => '${l?['bot_id'] ?? l?['bot']}' == '${b['id']}',
              orElse: () => null,
            );
            final listed = listing != null && '${listing['status']}' != 'unlisted';
            final name = '${b['name'] ?? b['handle'] ?? b['id']}';
            return ConsoleRow(
              leading: AppAvatar(
                name,
                size: 40,
                avatar: avatarOf(b),
                icon: server ? AppIcons.hub : AppIcons.layoutGrid,
              ),
              title: name,
              subtitle: [
                server ? context.l10n.mcpServer : 'app',
                '${b['url'] ?? asJsonMap(b['descriptor'])['url'] ?? ''}',
                perMinute(b['per_minute'] ?? asJsonMap(b['cost'])['per_minute']),
              ].where((v) => v.isNotEmpty && v != '—').join(' · '),
              status: listed ? 'listed' : '${b['status'] ?? 'unlisted'}',
              actions: [
                RowAction(
                  context.l10n.edit,
                  AppIcons.pencil,
                  () => server
                      ? host.widget.onAction('tools', 'mcp_update', {
                          'bot': b['id'],
                          'name': b['name'],
                          'url': b['url'] ?? asJsonMap(b['descriptor'])['url'],
                          'auth': b['auth'] ?? asJsonMap(b['descriptor'])['auth'],
                        })
                      : host.widget.onAction('bots', 'bot_edit', {
                          'bot': b['id'],
                          'name': b['name'],
                          'cost': b['cost'] ?? {if (b['per_minute'] != null) 'per_minute': b['per_minute']},
                          '_kind': '${b['kind'] ?? 'tool'}',
                        }),
                ),
                if (server) RowAction(context.l10n.signInClient, AppIcons.keyRound, () => mcpClient(host, b, name)),
                RowAction(
                  listed ? context.l10n.unlist : context.l10n.list,
                  listed ? AppIcons.eyeOff : AppIcons.store,
                  () => listed
                      ? host.widget.onDirectAction('market', 'unpublish', {'listing': listing['id']})
                      : host.widget.onAction('market', 'publish', {
                          'bot': b['id'],
                          'type': '${b['kind'] ?? 'tool'}',
                          'name': b['name'],
                          'description': b['description'],
                        }),
                ),
                RowAction(
                  context.l10n.delete2,
                  AppIcons.trash2,
                  () => host.widget.onAction(server ? 'tools' : 'bots', server ? 'mcp_delete' : 'bot_delete', {
                    'bot': b['id'],
                    '_name': name,
                  }),
                  danger: true,
                ),
              ],
            );
          },
        ),
    ],
    empty: host.context.l10n.noApps,
    emptyText: host.search.text.isEmpty
        ? host.context.l10n.peopleAddAppsFromTheMcp
        : host.context.l10n.noAppsMatchYourSearch,
    emptyIcon: AppIcons.layoutGrid,
  );
}

Future<void> mcpClient(AdminPageHostState host, Map<String, dynamic> server, String name) async {
  dynamic saved;
  try {
    saved = await host.widget.onDirectAction('tools', 'mcp_oauth_get', {'bot': server['id']});
  } catch (_) {
    return; // The console reports the error.
  }
  if (!host.mounted) return;
  final s = asJsonMap(saved);
  const extras = [
    ('authorization_endpoint', 'Authorization endpoint (optional)'),
    ('token_endpoint', 'Token endpoint (optional)'),
    ('scopes', 'Scopes (optional)'),
    ('params', 'Extra sign-in parameters (optional, name=value&…)'),
  ];
  final l10n = host.context.l10n;
  var remove = false;
  final typed = await askTexts(
    host.context,
    title: l10n.signInClientFor(name),
    text: l10n.forAProviderThatWillNot,
    above: [
      if (host.widget.oauthRedirectUri.isNotEmpty) CopyBox(host.widget.oauthRedirectUri, label: l10n.redirectAddress),
      if ('${s['client_id'] ?? ''}'.isNotEmpty)
        Builder(
          builder: (context) => WideButton(
            label: l10n.removeClient,
            icon: AppIcons.trash2,
            quiet: true,
            danger: true,
            onPressed: () {
              remove = true;
              Navigator.pop(context);
            },
          ),
        ),
    ],
    fields: [
      AskField(l10n.clientId, initial: '${s['client_id'] ?? ''}', code: true),
      AskField(
        l10n.clientSecret,
        hint: s['has_secret'] == true ? l10n.savedTypeANewOneTo : '',
        obscure: true,
        optional: true,
      ),
      for (final (key, label) in extras)
        AskField(l10n.data(label), initial: '${s[key] ?? ''}', code: true, optional: true),
    ],
  );
  if (typed == null && !remove) return;
  try {
    await host.widget.onDirectAction('tools', 'mcp_oauth_set', {
      'bot': server['id'],
      'client_id': typed?.first ?? '',
      if (typed != null) ...{
        if (typed[1].isNotEmpty) 'client_secret': typed[1],
        for (final (i, e) in extras.indexed) e.$1: typed[i + 2],
      },
    });
  } catch (_) {
    // The console reports the error.
  }
}
