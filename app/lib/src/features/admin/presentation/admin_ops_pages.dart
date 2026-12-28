import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';

Widget liveChip(AdminPageHostState host, String period) => AppChip(
  label: host.live ? host.context.l10n.live(period) : host.context.l10n.paused,
  icon: host.live ? AppIcons.radio : AppIcons.pause,
  selected: host.live,
  onTap: () => host.update(() => host.live = !host.live),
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
  final palette = chartPalette(host.context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: ConsoleText(
              '${node['id'] ?? 'This node'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: host.context.text.lead, fontWeight: host.context.weight(700)),
            ),
          ),
          liveChip(host, '5s'),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      ConsoleSection(
        title: host.context.l10n.resources,
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: host.context.space(8),
          runSpacing: host.context.space(12),
          children: [
            ChartGauge(
              label: host.context.l10n.cpuLoad,
              value: (load.isEmpty ? 0 : load.first) / (cores == 0 ? 1 : cores),
              size: 96,
              thickness: 10,
            ),
            ChartGauge(size: 96, thickness: 10, label: host.context.l10n.memory, value: memoryPercent / 100),
            ChartGauge(
              size: 96,
              thickness: 10,
              label: host.context.l10n.disk,
              value: asJsonNum(r['disk_used_percent']) / 100,
            ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleGrid(
        children: [
          ConsoleFigure(
            label: host.context.l10n.modules,
            value: '${node['plugins'] ?? 0}',
            hint: '${node['goroutines'] ?? 0} goroutines',
            icon: AppIcons.puzzle,
          ),
          ConsoleFigure(
            label: host.context.l10n.uptime,
            value: uptime(r['host_uptime_sec']),
            hint: '${r['cpu_cores'] ?? '—'} cores',
            icon: AppIcons.timer,
            tone: AppColors.cyanOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.disk,
            value: '${asJsonNum(r['disk_used_percent']).round()}%',
            hint: '${bytes(r['disk_used_bytes'])} of ${bytes(r['disk_total_bytes'])}',
            icon: AppIcons.database,
            progress: asJsonNum(r['disk_used_percent']) / 100,
            tone: AppColors.warningOf(host.context),
          ),
          ConsoleFigure(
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
            LiveChart(
              label: context.l10n.cpuLoad,
              samples: host.cpu,
              value: '${(host.cpu.isEmpty ? 0 : host.cpu.last).round()}%',
              subtitle: '${appL10n.data('load')} ${load.map((v) => v.toStringAsFixed(2)).join(' / ')}',
              color: AppColors.cyanOf(context),
            ),
            LiveChart(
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
      ConsoleList(
        title: host.context.l10n.moduleHealth,
        rows: [
          for (final p in plugins)
            ConsoleRow(
              leading: Icon(
                statusIcon(p['ok'] == true ? StatusTone.ok : StatusTone.bad),
                color: p['ok'] == true ? AppColors.successOf(host.context) : AppColors.dangerOf(host.context),
              ),
              title: '${p['name']}',
              subtitle: '${p['message'] ?? ''}',
              status: p['ok'] == true ? 'healthy' : 'error',
            ),
        ],
        empty: host.context.l10n.noTelemetryYet,
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleList(
        title: host.context.l10n.mesh,
        rows: [
          for (final n in nodes)
            ConsoleRow(
              leading: AppAvatar(
                '${n['id']}',
                size: 36,
                icon: n['is_central'] == true ? AppIcons.hub : AppIcons.server,
              ),
              title:
                  '${n['id']}${n['id'] == mesh['local_node'] ? ' (s node)' : ''}${n['is_central'] == true ? ' · central' : ''}',
              subtitle: host.context.l10n.lastSeen("${n['url'] ?? ''}", adminDate(n['last_seen'])),
              status: '${n['status'] ?? 'unknown'}',
            ),
        ],
        empty: host.context.l10n.thisNodeIsNotFederatedWith,
      ),
    ],
  );
}

Widget nodePluginsPage(AdminPageHostState host) {
  final plugins = asJsonMaps(asJsonMap(host.widget.results['admin.plugins_list'])['plugins']);
  final active = asJsonMap(asJsonMap(host.widget.results['admin.wiring'])['active']);
  bool loaded(Map<String, dynamic> p) => const {'loaded', 'initialized', 'started'}.contains('${p['state']}');
  final q = host.search.text.trim().toLowerCase();
  final shown = plugins.where((p) {
    final kind = '${p['type']}' == 'adapter' ? 'adapter' : 'namespace';
    return (host.filter == 'all' || host.filter == kind || (host.filter == 'error' && p['last_error'] != null)) &&
        (q.isEmpty || '${p['name']} ${p['type']} ${p['category']} ${p['provides']}'.toLowerCase().contains(q));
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
      ConsoleGrid(
        maxColumns: 3,
        minTileWidth: 180,
        children: [
          ConsoleFigure(
            label: host.context.l10n.loaded,
            value: '$loadedCount / ${plugins.length}',
            icon: AppIcons.puzzle,
            progress: plugins.isEmpty ? 0 : loadedCount / plugins.length,
          ),
          ConsoleFigure(
            label: host.context.l10n.activeAdapters,
            value: '${active.length}',
            hint: active.entries.map((e) => '${e.key}: ${e.value}').join(' · '),
            icon: AppIcons.cable,
            tone: AppColors.cyanOf(host.context),
          ),
          ConsoleFigure(
            label: host.context.l10n.errors,
            value: '$errors',
            icon: AppIcons.circleAlert,
            tone: errors > 0 ? AppColors.dangerOf(host.context) : AppColors.successOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(host.context.l10n.searchNamespacesAndAdapters),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.all, count: plugins.length),
          ConsoleFilter(
            'namespace',
            host.context.l10n.namespaces,
            icon: AppIcons.code,
            count: plugins.where((p) => '${p['type']}' != 'adapter').length,
          ),
          ConsoleFilter(
            'adapter',
            host.context.l10n.adapters2,
            icon: AppIcons.cable,
            count: plugins.where((p) => '${p['type']}' == 'adapter').length,
          ),
          if (errors > 0)
            ConsoleFilter('error', host.context.l10n.withErrors, icon: AppIcons.circleAlert, count: errors),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      for (final group in groups.entries) ...[
        ConsoleList(
          title: group.key,
          empty: '',
          rows: [
            for (final p in group.value)
              ConsoleRow(
                leading: AppAvatar(
                  '${p['name']}',
                  size: 36,
                  icon: '${p['type']}' == 'adapter' ? AppIcons.cable : AppIcons.code,
                ),
                title: '${p['name']}${p['version'] == null ? '' : '  v${p['version']}'}',
                subtitle: [
                  if (p['category'] != null && active['${p['category']}'] == p['name']) host.context.l10n.active,
                  stringList(p['provides']).join(', '),
                  p['state_changed'] == null
                      ? ''
                      : inlineText(
                          host.context,
                          'since ${adminDate(p['state_changed'])}',
                          'از ${adminDate(p['state_changed'])}',
                        ),
                  '${p['last_error'] ?? ''}',
                ].where((x) => x.isNotEmpty).join(' · '),
                status: '${p['last_error'] == null ? p['state'] : 'error'}',
                end: PackSwitch(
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
                    await host.widget.onDirectAction('admin', on ? 'plugins_load' : 'plugins_unload', {
                      'name': p['name'],
                    });
                  },
                ),
                actions: [
                  if (p['category'] != null && active['${p['category']}'] != p['name'])
                    RowAction(
                      host.context.l10n.makeActive,
                      AppIcons.circleDot,
                      () => host.widget.onDirectAction('admin', 'plugins_set_active', {
                        'category': p['category'],
                        'plugin': p['name'],
                      }),
                    ),
                ],
              ),
          ],
        ),
        SizedBox(height: host.context.space(14)),
      ],
      if (groups.isEmpty)
        ConsoleEmpty(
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
  final rows = all.where((line) {
    final level = logLevel('${line['level'] ?? 'log'}');
    return (host.filter == 'all' || host.filter == level) &&
        (q.isEmpty || '${line['logger']} ${line['host.context']} ${line['message']}'.toLowerCase().contains(q));
  }).toList()..sort((a, b) => '${a['time'] ?? ''}'.compareTo('${b['time'] ?? ''}'));
  final dump = rows
      .map((line) {
        final level = logLevel('${line['level'] ?? 'log'}').toUpperCase().padRight(5);
        return '${adminDate(line['time'])} $level ${line['logger'] == null ? '' : '[${line['logger']}] '}${line['message'] ?? ''}';
      })
      .join('\n');
  int count(String level) => all.where((l) => logLevel('${l['level'] ?? 'log'}') == level).length;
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
  final recent = minutes.length > 30 ? minutes.sublist(minutes.length - 30) : minutes;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      host.toolbar(
        ConsoleFilters<String>(
          selected: host.filter,
          onSelected: (v) => host.update(() => host.filter = v),
          options: [
            ConsoleFilter('all', host.context.l10n.all, count: all.length),
            ConsoleFilter('log', host.context.l10n.info, count: count('log'), icon: AppIcons.info),
            ConsoleFilter('warn', host.context.l10n.warnings, count: count('warn'), icon: AppIcons.warning),
            ConsoleFilter('error', host.context.l10n.errors, count: count('error'), icon: AppIcons.circleAlert),
          ],
        ),
        [
          liveChip(host, '3s'),
          IconButton(
            tooltip: host.context.l10n.copyFilteredLog,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: dump));
              host.tell(appL10n.filteredLogCopied);
            },
            icon: Icon(AppIcons.copy, size: host.context.iconSize(18)),
          ),
        ],
      ),
      if (recent.isNotEmpty) ...[
        SizedBox(height: host.context.space(14)),
        ConsoleSection(
          title: host.context.l10n.eventsPerMinute,
          child: ColumnChart(
            height: 84,
            columns: [
              for (final m in recent)
                ChartColumn(m, [
                  ChartSlice(
                    'info',
                    ((buckets[m]!['log'] ?? 0) + (buckets[m]!['debug'] ?? 0)).toDouble(),
                    scheme.primary.withValues(alpha: .55),
                  ),
                  ChartSlice('warn', (buckets[m]!['warn'] ?? 0).toDouble(), AppColors.warningOf(host.context)),
                  ChartSlice('error', (buckets[m]!['error'] ?? 0).toDouble(), AppColors.dangerOf(host.context)),
                ]),
            ],
          ),
        ),
      ],
      SizedBox(height: host.context.space(14)),
      host.searchBar(host.context.l10n.filterByText),
      SizedBox(height: host.context.space(14)),
      ConsoleList(
        title: '${rows.length} lines${all.length >= 500 ? ' · showing latest' : ''}',
        empty: host.context.l10n.noLinesYetForThisFilter,
        emptyIcon: AppIcons.scrollText,
        rows: [
          if (rows.isNotEmpty)
            SizedBox(
              height: 520,
              child: ListView.builder(
                padding: host.context.insets(const EdgeInsets.symmetric(vertical: 8)),
                itemCount: rows.length,
                itemBuilder: (_, index) => _LogLine(rows[index]),
              ),
            ),
        ],
      ),
      SizedBox(height: host.context.space(8)),
      ConsoleText(
        host.live
            ? host.context.l10n.updatedAtLive(TimeOfDay.now().format(host.context))
            : host.context.l10n.updatedAtPaused(TimeOfDay.now().format(host.context)),
        style: host.muted(),
      ),
    ],
  );
}

/// One line of the log: how bad it is as a bar at its start, so that the text
/// itself keeps the ink it is read in.
class _LogLine extends StatelessWidget {
  const _LogLine(this.line);
  final Map<String, dynamic> line;

  @override
  Widget build(BuildContext context) {
    final level = logLevel('${line['level'] ?? 'log'}');
    final p = context.palette;
    return Container(
      margin: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 3)),
      padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 10)),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            width: 3,
            color: switch (level) {
              'error' => p.danger,
              'warn' => AppColors.warningOf(context),
              _ => p.divider,
            },
          ),
        ),
      ),
      child: SelectableText.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${adminTime(line['time'])} ${level.toUpperCase().padRight(5)} ',
              style: TextStyle(color: p.secondary),
            ),
            TextSpan(text: '${line['logger'] == null ? '' : '[${line['logger']}] '}${line['message'] ?? ''}'),
          ],
        ),
        textDirection: TextDirection.ltr,
        style: TextStyle(color: p.ink, fontFamily: 'monospace', fontSize: context.text.small, height: 1.5),
      ),
    );
  }
}
