import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

Widget liveChip(AdminPageHostState host, String period) => FilterChip(
  selected: host.live,
  showCheckmark: false,
  avatar: Icon(
    host.live ? AppIcons.radio : AppIcons.pause,
    size: host.context.iconSize(18),
  ),
  label: AdminText(
    host.live ? host.context.l10n.live(period) : host.context.l10n.paused,
  ),
  onSelected: (value) => host.update(() => host.live = value),
);

Widget nodePage(AdminPageHostState host) {
  final stats = asJsonMap(host.widget.results['admin.node_stats']);
  final r = asJsonMap(stats['resources']);
  final node = asJsonMap(stats['node']);
  final telemetry = asJsonMap(host.widget.results['admin.telemetry']);
  final plugins = asJsonMaps(telemetry['plugins']);
  final mesh = asJsonMap(host.widget.results['federation.nodes_list']);
  final nodes = asJsonMaps(mesh['nodes']);
  final load = doubleList(r['load_avg']);
  final cores = asJsonNum(r['cpu_cores'], fallback: 1);
  final memoryPercent = asJsonNum(r['mem_used_percent']);
  final palette = adminPalette(host.context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: AdminText(
              '${node['id'] ?? 'This node'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: host.context.text.lead,
                fontWeight: host.context.weight(700),
              ),
            ),
          ),
          liveChip(host, '5s'),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      AdminSectionCard(
        title: host.context.l10n.resources,
        icon: AppIcons.gauge,
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: host.context.space(12),
          runSpacing: host.context.space(12),
          children: [
            AdminGauge(
              label: host.context.l10n.cpuLoad,
              value: (load.isEmpty ? 0 : load.first) / (cores == 0 ? 1 : cores),
            ),
            AdminGauge(
              label: host.context.l10n.memory,
              value: memoryPercent / 100,
            ),
            AdminGauge(
              label: host.context.l10n.disk,
              value: asJsonNum(r['disk_used_percent']) / 100,
            ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(14)),
      AdminGrid(
        children: [
          AdminStatCard(
            label: host.context.l10n.modules,
            value: '${node['plugins'] ?? 0}',
            hint: '${node['goroutines'] ?? 0} goroutines',
            icon: AppIcons.puzzle,
          ),
          AdminStatCard(
            label: host.context.l10n.uptime,
            value: uptime(r['host_uptime_sec']),
            hint: '${r['cpu_cores'] ?? '—'} cores',
            icon: AppIcons.timer,
            tone: AppColors.cyanOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.disk,
            value: '${asJsonNum(r['disk_used_percent']).round()}%',
            hint:
                '${bytes(r['disk_used_bytes'])} of ${bytes(r['disk_total_bytes'])}',
            icon: AppIcons.database,
            progress: asJsonNum(r['disk_used_percent']) / 100,
            tone: AppColors.warningOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.runtime,
            value: '${node['go_version'] ?? '—'}',
            hint: host.context.l10n.process(bytes(r['process_rss_bytes'])),
            icon: AppIcons.code,
            tone: AppColors.successOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 700;
          final charts = <Widget>[
            AdminLiveChart(
              label: context.l10n.cpuLoad,
              samples: host.cpu,
              value: '${(host.cpu.isEmpty ? 0 : host.cpu.last).round()}%',
              subtitle:
                  '${appL10n.data('load')} ${load.map((v) => v.toStringAsFixed(2)).join(' / ')}',
              color: AppColors.cyanOf(context),
            ),
            AdminLiveChart(
              label: context.l10n.memory,
              samples: host.memory,
              value: '${memoryPercent.round()}%',
              subtitle: context.l10n.ofProcess(
                bytes(r['mem_used_bytes']),
                bytes(r['mem_total_bytes']),
                bytes(r['process_rss_bytes']),
              ),
              color: palette.first,
            ),
          ];
          if (narrow) {
            return Column(
              children: [
                charts[0],
                SizedBox(height: context.space(12)),
                charts[1],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: charts[0]),
              SizedBox(width: context.space(12)),
              Expanded(child: charts[1]),
            ],
          );
        },
      ),
      SizedBox(height: host.context.space(14)),
      AdminSectionCard(
        title: host.context.l10n.moduleHealth,
        icon: AppIcons.shieldPlus,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: plugins.isEmpty
            ? Padding(
                padding: host.context.insets(const EdgeInsets.all(12)),
                child: AdminText(
                  host.context.l10n.noTelemetryYet,
                  style: host.muted(),
                ),
              )
            : Column(
                children: [
                  for (final p in plugins)
                    ListTile(
                      leading: Icon(
                        adminToneIcon(
                          p['ok'] == true ? AdminTone.ok : AdminTone.bad,
                        ),
                        color: p['ok'] == true
                            ? AppColors.successOf(host.context)
                            : AppColors.dangerOf(host.context),
                      ),
                      title: AdminText(
                        '${p['name']}',
                        style: TextStyle(fontWeight: host.context.weight(700)),
                      ),
                      subtitle: AdminText('${p['message'] ?? ''}'),
                      trailing: AdminStatusPill(
                        p['ok'] == true ? 'healthy' : 'error',
                      ),
                    ),
                ],
              ),
      ),
      SizedBox(height: host.context.space(14)),
      AdminSectionCard(
        title: host.context.l10n.mesh,
        icon: AppIcons.hub,
        padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
        child: nodes.isEmpty
            ? Padding(
                padding: host.context.insets(const EdgeInsets.all(12)),
                child: AdminText(
                  host.context.l10n.thisNodeIsNotFederatedWith,
                  style: host.muted(),
                ),
              )
            : Column(
                children: [
                  for (final n in nodes)
                    ListTile(
                      leading: AppAvatar(
                        '${n['id']}',
                        size: 36,
                        icon: n['is_central'] == true
                            ? AppIcons.hub
                            : AppIcons.server,
                      ),
                      title: AdminText(
                        '${n['id']}${n['id'] == mesh['local_node'] ? ' (s node)' : ''}${n['is_central'] == true ? ' · central' : ''}',
                        style: TextStyle(fontWeight: host.context.weight(700)),
                      ),
                      subtitle: AdminText(
                        host.context.l10n.lastSeen(
                          "${n['url'] ?? ''}",
                          adminDate(n['last_seen']),
                        ),
                      ),
                      trailing: AdminStatusPill('${n['status'] ?? 'unknown'}'),
                    ),
                ],
              ),
      ),
    ],
  );
}

Widget nodePluginsPage(AdminPageHostState host) {
  final plugins = asJsonMaps(
    asJsonMap(host.widget.results['admin.plugins_list'])['plugins'],
  );
  final active = asJsonMap(
    asJsonMap(host.widget.results['admin.wiring'])['active'],
  );
  bool loaded(Map<String, dynamic> p) =>
      const {'loaded', 'initialized', 'started'}.contains('${p['state']}');
  final q = host.search.text.trim().toLowerCase();
  final shown = plugins.where((p) {
    final kind = '${p['type']}' == 'adapter' ? 'adapter' : 'namespace';
    return (host.filter == 'all' ||
            host.filter == kind ||
            (host.filter == 'error' && p['last_error'] != null)) &&
        (q.isEmpty ||
            '${p['name']} ${p['type']} ${p['category']} ${p['provides']}'
                .toLowerCase()
                .contains(q));
  }).toList();
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final p in shown) {
    final key = '${p['type']}' == 'adapter'
        ? host.context.l10n.adapters("${p['category'] ?? 'other'}")
        : host.context.l10n.actionNamespaces;
    (groups[key] ??= []).add(p);
  }
  final errors = plugins.where((p) => p['last_error'] != null).length;
  final loadedCount = plugins.where(loaded).length;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminGrid(
        maxColumns: 3,
        minTileWidth: 180,
        children: [
          AdminStatCard(
            label: host.context.l10n.loaded,
            value: '$loadedCount / ${plugins.length}',
            icon: AppIcons.puzzle,
            progress: plugins.isEmpty ? 0 : loadedCount / plugins.length,
          ),
          AdminStatCard(
            label: host.context.l10n.activeAdapters,
            value: '${active.length}',
            hint: active.entries.map((e) => '${e.key}: ${e.value}').join(' · '),
            icon: AppIcons.cable,
            tone: AppColors.cyanOf(host.context),
          ),
          AdminStatCard(
            label: host.context.l10n.errors,
            value: '$errors',
            icon: AppIcons.circleAlert,
            tone: errors > 0
                ? AppColors.dangerOf(host.context)
                : AppColors.successOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.searchNamespacesAndAdapters,
        onChanged: (_) => host.update(() {}),
      ),
      SizedBox(height: host.context.space(12)),
      AdminFilterChips<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          AdminFilterOption(
            'all',
            host.context.l10n.all,
            count: plugins.length,
          ),
          AdminFilterOption(
            'namespace',
            host.context.l10n.namespaces,
            icon: AppIcons.code,
            count: plugins.where((p) => '${p['type']}' != 'adapter').length,
          ),
          AdminFilterOption(
            'adapter',
            host.context.l10n.adapters2,
            icon: AppIcons.cable,
            count: plugins.where((p) => '${p['type']}' == 'adapter').length,
          ),
          if (errors > 0)
            AdminFilterOption(
              'error',
              host.context.l10n.withErrors,
              icon: AppIcons.circleAlert,
              count: errors,
            ),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      for (final group in groups.entries) ...[
        AdminSectionCard(
          title: group.key,
          padding: host.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
          child: Column(
            children: [
              for (final p in group.value)
                host.adaptiveTile(
                  leading: AppAvatar(
                    '${p['name']}',
                    size: 36,
                    icon: '${p['type']}' == 'adapter'
                        ? AppIcons.cable
                        : AppIcons.code,
                  ),
                  title: AdminText(
                    '${p['name']}${p['version'] == null ? '' : '  v${p['version']}'}',
                    style: TextStyle(fontWeight: host.context.weight(700)),
                  ),
                  subtitle: AdminText(
                    [
                      stringList(p['provides']).join(', '),
                      p['state_changed'] == null
                          ? ''
                          : 'since ${adminDate(p['state_changed'])}',
                      '${p['last_error'] ?? ''}',
                    ].where((x) => x.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    if (p['category'] != null &&
                        active['${p['category']}'] == p['name'])
                      AdminPageContentTag(
                        host.context.l10n.active,
                        icon: AppIcons.circleDot,
                      )
                    else if (p['category'] != null)
                      TextButton(
                        onPressed: () => host.widget.onDirectAction(
                          'admin',
                          'plugins_set_active',
                          {'category': p['category'], 'plugin': p['name']},
                        ),
                        child: AdminText(host.context.l10n.makeActive),
                      ),
                    AdminStatusPill(
                      '${p['last_error'] == null ? p['state'] : 'error'}',
                    ),
                    PackSwitch(
                      value: loaded(p),
                      onChanged: (on) async {
                        if (!on &&
                            !await host.showConfirm(
                              host.context.l10n.unload("${p['name']}"),
                              host.context.l10n.itsActionsStopAnsweringUntilIt,
                              host.context.l10n.unload2,
                            )) {
                          return;
                        }
                        await host.widget.onDirectAction(
                          'admin',
                          on ? 'plugins_load' : 'plugins_unload',
                          {'name': p['name']},
                        );
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
        SizedBox(height: host.context.space(14)),
      ],
      if (groups.isEmpty)
        AdminEmptyState(
          host.context.l10n.noModulesMatch,
          host.context.l10n.tryADifferentNamespaceOrAdapter,
          icon: AppIcons.puzzle,
        ),
    ],
  );
}

Widget logsPage(AdminPageHostState host) {
  final all = asJsonMaps(asJsonMap(host.widget.results['admin.logs'])['logs']);
  final q = host.search.text.trim().toLowerCase();
  final rows =
      all.where((line) {
          final level = logLevel('${line['level'] ?? 'log'}');
          return (host.filter == 'all' || host.filter == level) &&
              (q.isEmpty ||
                  '${line['logger']} ${line['host.context']} ${line['message']}'
                      .toLowerCase()
                      .contains(q));
        }).toList()
        ..sort((a, b) => '${a['time'] ?? ''}'.compareTo('${b['time'] ?? ''}'));
  final dump = rows
      .map((line) {
        final level = logLevel(
          '${line['level'] ?? 'log'}',
        ).toUpperCase().padRight(5);
        return '${adminDate(line['time'])} $level ${line['logger'] == null ? '' : '[${line['logger']}] '}${line['message'] ?? ''}';
      })
      .join('\n');
  int count(String level) =>
      all.where((l) => logLevel('${l['level'] ?? 'log'}') == level).length;
  final scheme = Theme.of(host.context).colorScheme;
  // Events per minute over the window on screen, split by level.
  final buckets = <String, Map<String, int>>{};
  for (final line in all) {
    final t = adminTime(line['time']);
    if (t.length < 5) continue;
    final minute = t.substring(0, 5);
    final level = logLevel('${line['level'] ?? 'log'}');
    final bucket = buckets[minute] ??= {};
    bucket[level] = (bucket[level] ?? 0) + 1;
  }
  final minutes = buckets.keys.toList()..sort();
  final recent = minutes.length > 30
      ? minutes.sublist(minutes.length - 30)
      : minutes;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      host.toolbar(
        AdminFilterChips<String>(
          selected: host.filter,
          onSelected: (v) => host.update(() => host.filter = v),
          options: [
            AdminFilterOption('all', host.context.l10n.all, count: all.length),
            AdminFilterOption(
              'log',
              host.context.l10n.info,
              count: count('log'),
              icon: AppIcons.info,
            ),
            AdminFilterOption(
              'warn',
              host.context.l10n.warnings,
              count: count('warn'),
              icon: AppIcons.warning,
            ),
            AdminFilterOption(
              'error',
              host.context.l10n.errors,
              count: count('error'),
              icon: AppIcons.circleAlert,
            ),
          ],
        ),
        [
          liveChip(host, '3s'),
          IconButton.filledTonal(
            tooltip: host.context.l10n.copyFilteredLog,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: dump));
              if (host.mounted) {
                ScaffoldMessenger.of(host.context).showSnackBar(
                  SnackBar(
                    content: AdminText(host.context.l10n.filteredLogCopied),
                  ),
                );
              }
            },
            icon: Icon(AppIcons.copy, size: host.context.iconSize(18)),
          ),
        ],
      ),
      if (recent.isNotEmpty) ...[
        SizedBox(height: host.context.space(14)),
        AdminSectionCard(
          title: host.context.l10n.eventsPerMinute,
          icon: AppIcons.chartNoAxesCombined,
          child: AdminColumnChart(
            height: 84,
            columns: [
              for (final m in recent)
                AdminColumn(m, [
                  AdminChartSlice(
                    'info',
                    ((buckets[m]!['log'] ?? 0) + (buckets[m]!['debug'] ?? 0))
                        .toDouble(),
                    scheme.primary.withValues(alpha: .55),
                  ),
                  AdminChartSlice(
                    'warn',
                    (buckets[m]!['warn'] ?? 0).toDouble(),
                    AppColors.warningOf(host.context),
                  ),
                  AdminChartSlice(
                    'error',
                    (buckets[m]!['error'] ?? 0).toDouble(),
                    AppColors.dangerOf(host.context),
                  ),
                ]),
            ],
          ),
        ),
      ],
      SizedBox(height: host.context.space(14)),
      AdminSearchField(
        controller: host.search,
        hint: host.context.l10n.filterByText,
        onChanged: (_) => host.update(() {}),
      ),
      SizedBox(height: host.context.space(14)),
      CornerClip(
        corners: BorderRadius.circular(AppShape.innerOf(host.context) - 4),
        child: Container(
          height: 520,
          color: const Color(0xFF07101C),
          child: Column(
            children: [
              Container(
                padding: host.context.insets(
                  const EdgeInsets.fromLTRB(16, 10, 16, 10),
                ),
                color: const Color(0xFF0D1A2B),
                child: Row(
                  children: [
                    for (final c in [
                      AppColors.dangerOf(host.context),
                      AppColors.warningOf(host.context),
                      AppColors.successOf(host.context),
                    ]) ...[
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: host.context.space(6)),
                    ],
                    SizedBox(width: host.context.space(8)),
                    Expanded(
                      child: AdminText(
                        '${rows.length} lines${all.length >= 500 ? ' · showing latest' : ''}',
                        style: TextStyle(
                          color: Theme.of(
                            host.context,
                          ).colorScheme.onSurfaceVariant,
                          fontSize: host.context.text.small,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: rows.isEmpty
                    ? Center(
                        child: AdminText(
                          host.context.l10n.noLinesYetForThisFilter,
                          style: TextStyle(
                            color: Theme.of(
                              host.context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: host.context.insets(const EdgeInsets.all(14)),
                        itemCount: rows.length,
                        itemBuilder: (_, index) {
                          final line = rows[index];
                          final level = logLevel('${line['level'] ?? 'log'}');
                          final color = level == 'error'
                              ? AppColors.dangerOf(host.context)
                              : level == 'warn'
                              ? AppColors.warningOf(host.context)
                              : level == 'debug'
                              ? Theme.of(
                                  host.context,
                                ).colorScheme.onSurfaceVariant
                              : Theme.of(host.context).colorScheme.onSurface;
                          return SelectableText(
                            '${adminTime(line['time'])} ${level.toUpperCase().padRight(5)} ${line['logger'] == null ? '' : '[${line['logger']}] '}${line['message'] ?? ''}',
                            style: TextStyle(
                              color: color,
                              fontFamily: 'monospace',
                              fontSize: host.context.text.small,
                              height: 1.55,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: host.context.space(8)),
      AdminText(
        host.live
            ? host.context.l10n.updatedAtLive(
                TimeOfDay.now().format(host.context),
              )
            : host.context.l10n.updatedAtPaused(
                TimeOfDay.now().format(host.context),
              ),
        style: host.muted(),
      ),
    ],
  );
}
