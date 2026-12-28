import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/capitalized.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_format.dart';
import 'admin_page_host.dart';
import 'admin_people_pages.dart';

Widget sandboxesPage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['spaces.admin_sandboxes']);
  final rows = asJsonMaps(response['sandboxes']);
  final mine = rows.where((r) => asJsonMap(r['project']).isNotEmpty || r['space_id'] != null).toList();
  final stray = rows.where((r) => !mine.contains(r)).toList();
  List<Widget> rowsOf(List<Map<String, dynamic>> values) => [
    for (final row in values)
      ConsoleRow(
        leading: AppAvatar('${asJsonMap(row['project'])['name'] ?? row['id']}', size: 36, icon: AppIcons.monitor),
        title: '${asJsonMap(row['project'])['name'] ?? row['machine'] ?? row['name'] ?? 'Unknown machine'}',
        subtitle: host.context.l10n.started2("${row['id']}", adminDate(row['started_at'] ?? row['created_at'])),
        copyable: true,
        status: 'running',
        end: asJsonMap(row['project']).isNotEmpty
            ? RowButton(
                onPressed: () => showProject(host, asJsonMap(row['project'])),
                label: host.context.l10n.openProject,
              )
            : RowButton(onPressed: () => terminateSandbox(host, row), label: host.context.l10n.terminate),
      ),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        maxColumns: 2,
        minTileWidth: 340,
        children: [
          ConsoleSection(
            title: host.context.l10n.runningNow,
            subtitle: host.context.l10n.everyOneIsBilledByProvider(
              '${response['provider'] ?? host.context.l10n.theProvider}',
            ),
            child: DonutPanel(
              size: 132,
              center: '${rows.length}',
              caption: 'machines',
              emptyLabel: host.context.l10n.noneRunning,
              slices: [
                ChartSlice(
                  host.context.l10n.projectsComputers,
                  mine.length.toDouble(),
                  AppColors.successOf(host.context),
                ),
                ChartSlice(
                  host.context.l10n.notUsedByAProject,
                  stray.length.toDouble(),
                  AppColors.warningOf(host.context),
                ),
              ],
            ),
          ),
          ConsoleFigure(
            label: host.context.l10n.notUsedByAProject,
            value: '${stray.length}',
            hint: stray.isEmpty
                ? host.context.l10n.everyRunningMachineBelongsToA
                : host.context.l10n.runningWithoutAProjectCheckThese,
            icon: AppIcons.warning,
            tone: stray.isEmpty ? AppColors.successOf(host.context) : AppColors.warningOf(host.context),
          ),
        ],
      ),
      if (stray.isNotEmpty) ...[
        SizedBox(height: host.context.space(16)),
        ConsoleList(
          title: host.context.l10n.notUsedByAProject,
          subtitle: host.context.l10n.theseRunAtTheProviderBut,
          rows: rowsOf(stray),
          empty: host.context.l10n.none,
        ),
      ],
      SizedBox(height: host.context.space(16)),
      ConsoleList(
        title: host.context.l10n.projectsComputers,
        rows: rowsOf(mine),
        empty: host.context.l10n.noProjectComputerIsRunningRight,
      ),
    ],
  );
}

Future<void> terminateSandbox(AdminPageHostState host, Map<String, dynamic> row) async {
  final ok = await askFirst(
    host.context,
    title: host.context.l10n.terminateThisMachine,
    text: host.context.l10n.runsAtTheProviderWithoutA("${row['machine'] ?? row['name'] ?? row['id']}"),
    action: host.context.l10n.terminate,
    danger: true,
  );
  if (!ok) return;
  try {
    await host.widget.onDirectAction('spaces', 'admin_terminate_sandbox', {'id': row['id']});
  } catch (_) {
    // The console reports the error.
  }
}

Widget storagePage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['spaces.admin_storage']);
  final all = asJsonMaps(response['volumes']);
  final q = host.search.text.trim().toLowerCase();
  final rows = all
      .where((v) => q.isEmpty || '${v['name']} ${v['id']} ${asJsonMap(v['project'])['name']}'.toLowerCase().contains(q))
      .toList();
  final used = rows.where((v) => asJsonMap(v['project']).isNotEmpty).toList();
  final unused = rows.where((v) => asJsonMap(v['project']).isEmpty).toList();
  final usedAll = all.where((v) => asJsonMap(v['project']).isNotEmpty).length;
  List<Widget> rowsOf(List<Map<String, dynamic>> values) => [
    for (final v in values)
      ConsoleRow(
        leading: AppAvatar(
          '${asJsonMap(v['project'])['name'] ?? v['name'] ?? v['id']}',
          size: 36,
          icon: AppIcons.database,
        ),
        title: '${asJsonMap(v['project'])['name'] ?? v['name'] ?? v['id']}',
        subtitle: [
          v['name'],
          v['id'],
          inlineText(host.context, 'created ${adminDate(v['created_at'])}', 'ایجاد ${adminDate(v['created_at'])}'),
        ].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
        copyable: true,
        end: asJsonMap(v['project']).isNotEmpty
            ? RowButton(
                onPressed: () => showProject(host, asJsonMap(v['project'])),
                label: host.context.l10n.openProject,
              )
            : null,
      ),
  ];
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.volumes,
          subtitle: '${response['provider'] ?? 'Provider'} storage',
          child: DonutPanel(
            size: 132,
            center: '${all.length}',
            caption: 'volumes',
            slices: [
              ChartSlice(
                host.context.l10n.holdingAProjectSFiles,
                usedAll.toDouble(),
                AppColors.successOf(host.context),
              ),
              ChartSlice(
                host.context.l10n.withNoProject,
                (all.length - usedAll).toDouble(),
                AppColors.warningOf(host.context),
              ),
            ],
          ),
        ),
        ConsoleFigure(
          label: host.context.l10n.withNoProject,
          value: '${all.length - usedAll}',
          hint: host.context.l10n.leftFromDeletedProjectsOrNot,
          icon: AppIcons.brushCleaning,
          tone: all.length == usedAll ? AppColors.successOf(host.context) : AppColors.warningOf(host.context),
        ),
      ],
    ),
    children: [
      host.searchBar(host.context.l10n.searchByProjectVolumeNameOr),
      SizedBox(height: host.context.space(16)),
      ConsoleList(
        title: host.context.l10n.projects(used.length),
        rows: rowsOf(used),
        empty: host.context.l10n.noVolumeHoldsAProjectS,
      ),
      if (unused.isNotEmpty) ...[
        SizedBox(height: host.context.space(16)),
        ConsoleList(
          title: host.context.l10n.noProject(unused.length),
          subtitle: host.context.l10n.nothingOnThisNodeUsesThese,
          rows: rowsOf(unused),
          empty: host.context.l10n.none,
        ),
      ],
    ],
  );
}

Widget categoriesPage(AdminPageHostState host) {
  final settings = asJsonMap(host.widget.results['settings.get']);
  final enabled = stringList(settings['categories']);
  const builtIn = {
    'productivity': AppIcons.circleCheck,
    'research': AppIcons.search,
    'coding': AppIcons.code,
    'writing': AppIcons.notebookPen,
    'design': AppIcons.palette,
    'data': AppIcons.database,
    'business': AppIcons.briefcase,
    'education': AppIcons.graduationCap,
    'finance': AppIcons.chartLine,
    'legal': AppIcons.gavel,
    'marketing': AppIcons.megaphone,
    'support': AppIcons.headset,
  };
  final custom = enabled.where((c) => !builtIn.containsKey(c)).toList()..sort();
  final q = host.search.text.trim().toLowerCase();
  bool match(String id) => q.isEmpty || id.contains(q);
  void toggle(String id) {
    final next = [...enabled];
    enabled.contains(id) ? next.remove(id) : next.add(id);
    host.widget.onDirectAction('settings', 'update', {'categories': next});
  }

  String label(String id) => host.context.l10n.dataLoose(capitalized(id.replaceAll('-', ' ')));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConsoleGrid(
        maxColumns: 2,
        minTileWidth: 260,
        children: [
          ConsoleFigure(
            label: host.context.l10n.shownInTheMarket,
            value: '${enabled.length}',
            hint: host.context.l10n.tapACategoryBelowToTurn,
            icon: AppIcons.shapes,
            progress: (builtIn.length + custom.length) == 0 ? 0 : enabled.length / (builtIn.length + custom.length),
          ),
          ConsoleFigure(
            label: host.context.l10n.custom,
            value: '${custom.length}',
            hint: host.context.l10n.addedForThisNode,
            icon: AppIcons.tag,
            tone: AppColors.cyanOf(host.context),
          ),
        ],
      ),
      SizedBox(height: host.context.space(18)),
      host.searchBar(
        host.context.l10n.filterCategories,
        actions: [
          PageAction(host.context.l10n.addCategory, AppIcons.plus, () => addCategory(host, enabled), main: true),
        ],
      ),
      SizedBox(height: host.context.space(16)),
      ConsoleSection(
        title: host.context.l10n.builtIn,
        subtitle: host.context.l10n.selectedCategoriesAreOfferedWhenListing,
        child: Wrap(
          spacing: host.context.space(8),
          children: [
            for (final e in builtIn.entries)
              if (match(e.key))
                AppChip(
                  label: label(e.key),
                  icon: e.value,
                  selected: enabled.contains(e.key),
                  onTap: () => toggle(e.key),
                ),
          ],
        ),
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleSection(
        title: host.context.l10n.custom,
        child: custom.where(match).isEmpty
            ? ConsoleText(
                custom.isEmpty
                    ? host.context.l10n.noCustomCategoriesYetAddOne
                    : host.context.l10n.noCustomCategoryMatches,
                style: host.muted(),
              )
            : Wrap(
                spacing: host.context.space(8),
                children: [
                  for (final id in custom)
                    if (match(id)) AppChip(label: label(id), icon: AppIcons.tag, onRemove: () => toggle(id)),
                ],
              ),
      ),
    ],
  );
}

Future<void> addCategory(AdminPageHostState host, List<String> enabled) async {
  String slug(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final l10n = host.context.l10n;
  final name = await askText(
    host.context,
    title: l10n.addCategory,
    label: l10n.name,
    hint: l10n.eGRealEstate,
    action: l10n.add2,
    check: (text) => slug(text).isEmpty ? l10n.useLatinLettersOrDigits : null,
  );
  if (name == null) return;
  final id = slug(name);
  await host.widget.onDirectAction('settings', 'update', {
    'categories': <String>{...enabled, id}.toList(),
  });
}
