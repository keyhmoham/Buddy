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
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

Widget buildAgentsPage(AdminPageContentState state) {
    final bots = asJsonMaps(
      asJsonMap(state.widget.results['admin.bots_list'])['bots'],
    ).where((b) => '${b['kind'] ?? 'agent'}' == 'agent').toList();
    final listings = asJsonMaps(
      asJsonMap(state.widget.results['market.catalog'])['listings'],
    );
    final byBot = <String, Map<String, dynamic>>{
      for (final l in listings) '${l['bot_id'] ?? l['bot']}': l,
    };
    String status(Map<String, dynamic> b) =>
        '${byBot['${b['id']}']?['status'] ?? 'unlisted'}';
    final q = state.search.text.trim().toLowerCase();
    final rows = bots.where((b) {
      return (state.filter == 'all' || state.filter == status(b)) &&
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
    final palette = adminPalette(state.context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        state.toolbar(
          AdminText(
            state.context.l10n.agentsOnThisNode(bots.length),
            style: TextStyle(fontSize: state.context.text.body, fontWeight: state.context.weight(700)),
          ),
          [
            OutlinedButton.icon(
              onPressed: () => state.widget.onAction(
                'bots',
                'agent_import_samples',
                const <String, dynamic>{},
              ),
              icon: Icon(AppIcons.download, size: state.context.iconSize(18)),
              label: AdminText(state.context.l10n.importCatalogue),
            ),
            FilledButton.icon(
              onPressed: () =>
                  state.widget.onAction('bots', 'bot_create', {'kind': 'agent'}),
              icon: Icon(AppIcons.plus, size: state.context.iconSize(18)),
              label: AdminText(state.context.l10n.addAgent),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            AdminSectionCard(
              title: state.context.l10n.marketplace,
              icon: AppIcons.store,
              child: AdminDonutPanel(
                size: 132,
                center: '${bots.length}',
                caption: 'agents',
                slices: [
                  AdminChartSlice(
                    state.context.l10n.listed,
                    count('approved').toDouble(),
                    AppColors.successOf(state.context),
                  ),
                  AdminChartSlice(
                    state.context.l10n.inReview,
                    count('pending').toDouble(),
                    AppColors.warningOf(state.context),
                  ),
                  AdminChartSlice(
                    state.context.l10n.denied,
                    count('denied').toDouble(),
                    AppColors.dangerOf(state.context),
                  ),
                  AdminChartSlice(
                    state.context.l10n.unlisted,
                    count('unlisted').toDouble(),
                    palette.first,
                  ),
                ],
              ),
            ),
            AdminSectionCard(
              title: state.context.l10n.backboneModels,
              icon: AppIcons.brain,
              child: AdminBarList(
                maxItems: 4,
                empty: state.context.l10n.noAgentsYet,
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
        SizedBox(height: state.context.space(18)),
        AdminSearchField(
          controller: state.search,
          hint: state.context.l10n.searchAgentNameHandleOwnerModel,
          onChanged: (_) => state.update(() {}),
        ),
        SizedBox(height: state.context.space(12)),
        AdminFilterChips<String>(
          selected: state.filter,
          onSelected: (v) => state.update(() => state.filter = v),
          options: [
            AdminFilterOption('all', state.context.l10n.all, count: bots.length),
            AdminFilterOption(
              'pending',
              state.context.l10n.review,
              count: count('pending'),
              icon: AppIcons.messageSquareText,
            ),
            AdminFilterOption(
              'approved',
              state.context.l10n.listed,
              count: count('approved'),
              icon: AppIcons.store,
            ),
            AdminFilterOption(
              'denied',
              state.context.l10n.denied,
              count: count('denied'),
              icon: AppIcons.blocked,
            ),
            AdminFilterOption(
              'unlisted',
              state.context.l10n.unlisted,
              count: count('unlisted'),
              icon: AppIcons.eyeOff,
            ),
          ],
        ),
        SizedBox(height: state.context.space(14)),
        AdminDataTable(
          empty: bots.isEmpty
              ? state.context.l10n.noAgentsHaveBeenCreatedOn
              : state.context.l10n.noAgentsMatchThisSearchOr,
          columns: [
            AdminTableColumn(state.context.l10n.agent, width: 240),
            AdminTableColumn(state.context.l10n.owner, width: 140),
            AdminTableColumn(state.context.l10n.backbone, width: 200),
            AdminTableColumn(state.context.l10n.rate, width: 110, align: TextAlign.end),
            AdminTableColumn(state.context.l10n.listing, width: 120),
            AdminTableColumn(state.context.l10n.actions, width: 220, align: TextAlign.end),
          ],
          rows: [for (final b in rows) state.agentRow(b, byBot['${b['id']}'])],
        ),
      ],
    );
  }

List<Widget> buildAgentRow(
  AdminPageContentState state,
    Map<String, dynamic> b,
    Map<String, dynamic>? listing,
  ) {
    final status = '${listing?['status'] ?? 'unlisted'}';
    final name = '${b['name'] ?? b['handle'] ?? 'Agent'}';
    return [
      state.personCell(
        name,
        '@${b['handle'] ?? shortId(b['id'])}',
        icon: AppIcons.bot,
        avatar: avatarOf(b),
      ),
      AdminText('@${b['owner_handle'] ?? shortId(b['owner_id'])}'),
      primaryCell(
        '${b['model'] ?? 'Default'}',
        '${b['provider'] ?? 'platform'}',
      ),
      AdminText(
        perMinute(b['per_minute'] ?? asJsonMap(b['cost'])['per_minute']),
        textAlign: TextAlign.end,
      ),
      AdminStatusPill(status == 'approved' ? 'listed' : status),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: state.context.space(4),
        children: [
          IconButton(
            tooltip: state.context.l10n.editAgent,
            onPressed: () => state.widget.onAction('bots', 'bot_edit', {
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
            icon: Icon(AppIcons.pencil, size: state.context.iconSize(18)),
          ),
          if (status == 'pending') ...[
            IconButton.filledTonal(
              tooltip: state.context.l10n.approveListing,
              onPressed: () => state.widget.onDirectAction('market', 'approve', {
                'listing': listing?['id'],
                'bot': b['id'],
              }),
              icon: Icon(
                AppIcons.check,
                size: state.context.iconSize(18),
                color: AppColors.successOf(state.context),
              ),
            ),
            IconButton(
              tooltip: state.context.l10n.denyListing,
              onPressed: () => state.widget.onAction('market', 'deny', {
                'listing': listing?['id'],
                'bot': b['id'],
                '_name': name,
              }),
              icon: Icon(
                AppIcons.blocked,
                size: state.context.iconSize(18),
                color: AppColors.dangerOf(state.context),
              ),
            ),
          ] else
            IconButton(
              tooltip: status == 'unlisted' ? state.context.l10n.listInMarket : state.context.l10n.unlist,
              onPressed: () => status == 'unlisted'
                  ? state.widget.onAction('market', 'publish', {
                      'bot': b['id'],
                      'type': 'agent',
                      'name': b['name'],
                      'description': b['description'],
                    })
                  : state.widget.onDirectAction('market', 'unpublish', {
                      'listing': listing?['id'],
                    }),
              icon: Icon(
                status == 'unlisted'
                    ? AppIcons.store
                    : AppIcons.eyeOff,
                size: state.context.iconSize(18),
              ),
            ),
          AppPopupMenuButton<String>(
            tooltip: state.context.l10n.more,
            onSelected: (_) => state.widget.onAction('bots', 'bot_delete', {
              'bot': b['id'],
              '_name': name,
            }),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: const Icon(AppIcons.trash2),
                  title: AdminText(state.context.l10n.deleteAgent),
                ),
              ),
            ],
          ),
        ],
      ),
    ];
  }

Widget buildAppsPage(AdminPageContentState state) {
    final bots = asJsonMaps(asJsonMap(state.widget.results['admin.bots_list'])['bots'])
        .where((b) {
          final kind = '${b['kind'] ?? ''}';
          return kind == 'tool' || kind == 'mcp';
        })
        .toList();
    // Servers rooms added from the MCP directory (Glama), shared by every room
    // that has one: who is signed in to each, and whether it has a sign-in app.
    final directory = asJsonMap(state.widget.results['tools.mcp_directory_list']);
    final fromDirectory = asJsonMaps(directory['servers']);
    final listings = asJsonMaps(
      asJsonMap(state.widget.results['market.catalog'])['listings'],
    );
    bool isServer(Map<String, dynamic> b) =>
        '${b['kind']}' == 'mcp' || asJsonMap(b['descriptor']).containsKey('url');
    final q = state.search.text.trim().toLowerCase();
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
              label: state.context.l10n.apps,
              value: '${bots.length}',
              icon: AppIcons.layoutGrid,
            ),
            AdminStatCard(
              label: state.context.l10n.fromMcpServers,
              value: '${bots.where(isServer).length}',
              icon: AppIcons.hub,
              tone: AppColors.cyanOf(state.context),
            ),
            AdminStatCard(
              label: directory['enabled'] == false
                  ? state.context.l10n.mcpDirectoryOff
                  : state.context.l10n.fromTheMcpDirectory,
              value: '${fromDirectory.length}',
              icon: AppIcons.search,
              tone: AppColors.cyanOf(state.context),
            ),
            AdminStatCard(
              label: state.context.l10n.inTheCatalog,
              value:
                  '${bots.where((b) => listedIds.contains('${b['id']}')).length}',
              icon: AppIcons.store,
              tone: AppColors.successOf(state.context),
              progress: bots.isEmpty
                  ? 0
                  : bots.where((b) => listedIds.contains('${b['id']}')).length /
                        bots.length,
            ),
          ],
        ),
        SizedBox(height: state.context.space(18)),
        state.toolbar(
          AdminSearchField(
            controller: state.search,
            hint: state.context.l10n.searchApps,
            onChanged: (_) => state.update(() {}),
          ),
          [
            FilledButton.icon(
              onPressed: () =>
                  state.widget.onAction('tools', 'mcp_register', const {}),
              icon: Icon(AppIcons.plus, size: state.context.iconSize(18)),
              label: AdminText(state.context.l10n.addAnApp),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        state.appSection(state.context.l10n.apps2(rows.length), rows, listings, isServer),
      ],
    );
  }

Widget buildAppSection(
  AdminPageContentState state,
    String title,
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> listings,
    bool Function(Map<String, dynamic>) isServer,
  ) {
    return AdminSectionCard(
      title: title,
      icon: AppIcons.layoutGrid,
      padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
      child: rows.isEmpty
          ? AdminEmptyState(
              state.context.l10n.noApps,
              state.search.text.isEmpty
                  ? state.context.l10n.peopleAddAppsFromTheMcp
                  : state.context.l10n.noAppsMatchYourSearch,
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
                            (l) =>
                                '${l?['bot_id'] ?? l?['bot']}' == '${b['id']}',
                            orElse: () => null,
                          );
                      final listed =
                          listing != null &&
                          '${listing['status']}' != 'unlisted';
                      final name = '${b['name'] ?? b['handle'] ?? b['id']}';
                      return state.adaptiveTile(
                        leading: AdminAvatar(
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
                              b['per_minute'] ?? asJsonMap(b['cost'])['per_minute'],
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
                                ? state.widget.onAction('tools', 'mcp_update', {
                                    'bot': b['id'],
                                    'name': b['name'],
                                    'url':
                                        b['url'] ??
                                        asJsonMap(b['descriptor'])['url'],
                                    'auth':
                                        b['auth'] ??
                                        asJsonMap(b['descriptor'])['auth'],
                                  })
                                : state.widget.onAction('bots', 'bot_edit', {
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
                            icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
                          ),
                          if (server)
                            IconButton(
                              tooltip: context.l10n.signInClient,
                              onPressed: () => state.mcpClient(b, name),
                              icon: Icon(AppIcons.keyRound, size: context.iconSize(18)),
                            ),
                          IconButton(
                            tooltip: listed ? context.l10n.unlist : context.l10n.list,
                            onPressed: () => listed
                                ? state.widget.onDirectAction('market', 'unpublish', {
                                    'listing': listing['id'],
                                  })
                                : state.widget.onAction('market', 'publish', {
                                    'bot': b['id'],
                                    'type': '${b['kind'] ?? 'tool'}',
                                    'name': b['name'],
                                    'description': b['description'],
                                  }),
                            icon: Icon(
                              listed
                                  ? AppIcons.eyeOff
                                  : AppIcons.store,
                              size: context.iconSize(18),
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.delete2,
                            onPressed: () => state.widget.onAction(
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

Future<void> buildMcpClient(AdminPageContentState state, Map<String, dynamic> server, String name) async {
    dynamic saved;
    try {
      saved = await state.widget.onDirectAction('tools', 'mcp_oauth_get', {
        'bot': server['id'],
      });
    } catch (_) {
      return; // The console reports the error.
    }
    if (!state.mounted) return;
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
      context: state.context,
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
                AdminText(
                  context.l10n.forAProviderThatWillNot,
                ),
                if (state.widget.oauthRedirectUri.isNotEmpty) ...[
                  SizedBox(height: context.space(12)),
                  AdminKeyValue(
                    context.l10n.redirectAddress,
                    state.widget.oauthRedirectUri,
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
              onPressed: () => Navigator.pop(context, {
                'bot': server['id'],
                'client_id': '',
              }),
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
      await state.widget.onDirectAction('tools', 'mcp_oauth_set', body);
    } catch (_) {
      // The console reports the error.
    }
  }
