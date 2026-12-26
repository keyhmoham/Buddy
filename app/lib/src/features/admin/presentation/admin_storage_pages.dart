import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_format.dart';
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_widgets.dart';

Widget buildSandboxesPage(AdminPageContentState state) {
    final response = asJsonMap(state.widget.results['spaces.admin_sandboxes']);
    final rows = asJsonMaps(response['sandboxes']);
    final mine = rows
        .where((r) => asJsonMap(r['project']).isNotEmpty || r['space_id'] != null)
        .toList();
    final stray = rows.where((r) => !mine.contains(r)).toList();
    Widget list(List<Map<String, dynamic>> values, String empty) =>
        values.isEmpty
        ? Padding(
            padding: state.context.insets(const EdgeInsets.all(12)),
            child: AdminText(empty, style: state.muted()),
          )
        : Column(
            children: [
              for (final row in values)
                state.adaptiveTile(
                  leading: AdminAvatar(
                    '${asJsonMap(row['project'])['name'] ?? row['id']}',
                    icon: AppIcons.monitor,
                  ),
                  title: AdminText(
                    '${asJsonMap(row['project'])['name'] ?? row['machine'] ?? row['name'] ?? 'Unknown machine'}',
                    style: TextStyle(fontWeight: state.context.weight(700)),
                  ),
                  subtitle: SelectableText(
                    state.context.l10n.started2("${row['id']}", adminDate(row['started_at'] ?? row['created_at'])),
                  ),
                  actions: [
                    const AdminStatusPill('running'),
                    if (asJsonMap(row['project']).isNotEmpty)
                      TextButton(
                        onPressed: () => state.showProject(asJsonMap(row['project'])),
                        child: AdminText(state.context.l10n.openProject),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => state.terminateSandbox(row),
                        icon: Icon(
                          AppIcons.power,
                          size: state.context.iconSize(18),
                        ),
                        label: AdminText(state.context.l10n.terminate),
                      ),
                  ],
                ),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            AdminSectionCard(
              title: state.context.l10n.runningNow,
              icon: AppIcons.monitor,
              subtitle:
                  state.context.l10n.everyOneIsBilledByProvider('${response['provider'] ?? state.context.l10n.theProvider}'),
              child: AdminDonutPanel(
                size: 132,
                center: '${rows.length}',
                caption: 'machines',
                emptyLabel: state.context.l10n.noneRunning,
                slices: [
                  AdminChartSlice(
                    state.context.l10n.projectsComputers,
                    mine.length.toDouble(),
                    AppColors.successOf(state.context),
                  ),
                  AdminChartSlice(
                    state.context.l10n.notUsedByAProject,
                    stray.length.toDouble(),
                    AppColors.warningOf(state.context),
                  ),
                ],
              ),
            ),
            AdminStatCard(
              label: state.context.l10n.notUsedByAProject,
              value: '${stray.length}',
              hint: stray.isEmpty
                  ? state.context.l10n.everyRunningMachineBelongsToA
                  : state.context.l10n.runningWithoutAProjectCheckThese,
              icon: AppIcons.warning,
              tone: stray.isEmpty ? AppColors.successOf(state.context) : AppColors.warningOf(state.context),
            ),
          ],
        ),
        if (stray.isNotEmpty) ...[
          SizedBox(height: state.context.space(16)),
          AdminSectionCard(
            title: state.context.l10n.notUsedByAProject,
            icon: AppIcons.warning,
            subtitle:
                state.context.l10n.theseRunAtTheProviderBut,
            padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
            child: list(stray, state.context.l10n.none),
          ),
        ],
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.projectsComputers,
          icon: AppIcons.folder,
          padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
          child: list(mine, state.context.l10n.noProjectComputerIsRunningRight),
        ),
      ],
    );
  }

Future<void> buildTerminateSandbox(AdminPageContentState state, Map<String, dynamic> row) async {
    final ok = await showAppDialog<bool>(
      context: state.context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.power),
        title: AdminText(context.l10n.terminateThisMachine),
        content: AdminText(
          context.l10n.runsAtTheProviderWithoutA("${row['machine'] ?? row['name'] ?? row['id']}"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: AdminText(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: AdminText(context.l10n.terminate),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await state.widget.onDirectAction('spaces', 'admin_terminate_sandbox', {
        'id': row['id'],
      });
    } catch (_) {
      // The console reports the error.
    }
  }

Widget buildStoragePage(AdminPageContentState state) {
    final response = asJsonMap(state.widget.results['spaces.admin_storage']);
    final all = asJsonMaps(response['volumes']);
    final q = state.search.text.trim().toLowerCase();
    final rows = all
        .where(
          (v) =>
              q.isEmpty ||
              '${v['name']} ${v['id']} ${asJsonMap(v['project'])['name']}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    final used = rows.where((v) => asJsonMap(v['project']).isNotEmpty).toList();
    final unused = rows.where((v) => asJsonMap(v['project']).isEmpty).toList();
    final usedAll = all.where((v) => asJsonMap(v['project']).isNotEmpty).length;
    Widget list(List<Map<String, dynamic>> values, String empty) =>
        values.isEmpty
        ? Padding(
            padding: state.context.insets(const EdgeInsets.all(12)),
            child: AdminText(empty, style: state.muted()),
          )
        : Column(
            children: [
              for (final v in values)
                state.adaptiveTile(
                  leading: AdminAvatar(
                    '${asJsonMap(v['project'])['name'] ?? v['name'] ?? v['id']}',
                    icon: AppIcons.database,
                  ),
                  title: AdminText(
                    '${asJsonMap(v['project'])['name'] ?? v['name'] ?? v['id']}',
                    style: TextStyle(fontWeight: state.context.weight(700)),
                  ),
                  subtitle: SelectableText(
                    [
                      v['name'],
                      v['id'],
                      'created ${adminDate(v['created_at'])}',
                    ].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
                  ),
                  actions: [
                    if (asJsonMap(v['project']).isNotEmpty)
                      TextButton(
                        onPressed: () => state.showProject(asJsonMap(v['project'])),
                        child: AdminText(state.context.l10n.openProject),
                      ),
                  ],
                ),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            AdminSectionCard(
              title: state.context.l10n.volumes,
              icon: AppIcons.database,
              subtitle: '${response['provider'] ?? 'Provider'} storage',
              child: AdminDonutPanel(
                size: 132,
                center: '${all.length}',
                caption: 'volumes',
                slices: [
                  AdminChartSlice(
                    state.context.l10n.holdingAProjectSFiles,
                    usedAll.toDouble(),
                    AppColors.successOf(state.context),
                  ),
                  AdminChartSlice(
                    state.context.l10n.withNoProject,
                    (all.length - usedAll).toDouble(),
                    AppColors.warningOf(state.context),
                  ),
                ],
              ),
            ),
            AdminStatCard(
              label: state.context.l10n.withNoProject,
              value: '${all.length - usedAll}',
              hint: state.context.l10n.leftFromDeletedProjectsOrNot,
              icon: AppIcons.brushCleaning,
              tone: all.length == usedAll
                  ? AppColors.successOf(state.context)
                  : AppColors.warningOf(state.context),
            ),
          ],
        ),
        SizedBox(height: state.context.space(18)),
        AdminSearchField(
          controller: state.search,
          hint: state.context.l10n.searchByProjectVolumeNameOr,
          onChanged: (_) => state.update(() {}),
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: state.context.l10n.projects(used.length),
          icon: AppIcons.folder,
          padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
          child: list(used, state.context.l10n.noVolumeHoldsAProjectS),
        ),
        if (unused.isNotEmpty) ...[
          SizedBox(height: state.context.space(16)),
          AdminSectionCard(
            title: state.context.l10n.noProject(unused.length),
            icon: AppIcons.brushCleaning,
            subtitle:
                state.context.l10n.nothingOnThisNodeUsesThese,
            padding: state.context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 8)),
            child: list(unused, state.context.l10n.none),
          ),
        ],
      ],
    );
  }

Widget buildCategoriesPage(AdminPageContentState state) {
    final scheme = Theme.of(state.context).colorScheme;
    final settings = asJsonMap(state.widget.results['settings.get']);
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
    final custom = enabled.where((c) => !builtIn.containsKey(c)).toList()
      ..sort();
    final q = state.search.text.trim().toLowerCase();
    bool match(String id) => q.isEmpty || id.contains(q);
    void toggle(String id) {
      final next = [...enabled];
      enabled.contains(id) ? next.remove(id) : next.add(id);
      state.widget.onDirectAction('settings', 'update', {'categories': next});
    }

    String label(String id) => id.isEmpty
        ? id
        : '${id[0].toUpperCase()}${id.substring(1).replaceAll('-', ' ')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 260,
          children: [
            AdminStatCard(
              label: state.context.l10n.shownInTheMarket,
              value: '${enabled.length}',
              hint: state.context.l10n.tapACategoryBelowToTurn,
              icon: AppIcons.shapes,
              progress: (builtIn.length + custom.length) == 0
                  ? 0
                  : enabled.length / (builtIn.length + custom.length),
            ),
            AdminStatCard(
              label: state.context.l10n.custom,
              value: '${custom.length}',
              hint: state.context.l10n.addedForThisNode,
              icon: AppIcons.tag,
              tone: AppColors.cyanOf(state.context),
            ),
          ],
        ),
        SizedBox(height: state.context.space(18)),
        state.toolbar(
          AdminSearchField(
            controller: state.search,
            hint: state.context.l10n.filterCategories,
            onChanged: (_) => state.update(() {}),
          ),
          [
            FilledButton.icon(
              onPressed: () => state.addCategory(enabled),
              icon: Icon(AppIcons.plus, size: state.context.iconSize(18)),
              label: AdminText(state.context.l10n.addCategory),
            ),
          ],
        ),
        SizedBox(height: state.context.space(16)),
        AdminSectionCard(
          title: 'Built-in',
          icon: AppIcons.package,
          subtitle: state.context.l10n.selectedCategoriesAreOfferedWhenListing,
          child: Wrap(
            spacing: state.context.space(8),
            runSpacing: state.context.space(8),
            children: [
              for (final e in builtIn.entries)
                if (match(e.key))
                  FilterChip(
                    selected: enabled.contains(e.key),
                    avatar: Icon(e.value, size: state.context.iconSize(18)),
                    label: AdminText(label(e.key)),
                    onSelected: (_) => toggle(e.key),
                  ),
            ],
          ),
        ),
        SizedBox(height: state.context.space(14)),
        AdminSectionCard(
          title: state.context.l10n.custom,
          icon: AppIcons.tag,
          child: custom.where(match).isEmpty
              ? AdminText(
                  custom.isEmpty
                      ? state.context.l10n.noCustomCategoriesYetAddOne
                      : state.context.l10n.noCustomCategoryMatches,
                  style: state.muted(),
                )
              : Wrap(
                  spacing: state.context.space(8),
                  runSpacing: state.context.space(8),
                  children: [
                    for (final id in custom)
                      if (match(id))
                        InputChip(
                          label: AdminText(label(id)),
                          avatar: Icon(
                            AppIcons.tag,
                            size: state.context.iconSize(18),
                            color: scheme.primary,
                          ),
                          deleteIcon: Icon(AppIcons.close, size: state.context.iconSize(18)),
                          deleteButtonTooltipMessage: state.context.l10n.remove,
                          onDeleted: () => toggle(id),
                        ),
                  ],
                ),
        ),
      ],
    );
  }

Future<void> buildAddCategory(AdminPageContentState state, List<String> enabled) async {
    final controller = TextEditingController();
    String slug(String value) => value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final value = await showAppDialog<String>(
      context: state.context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          icon: const Icon(AppIcons.tag),
          title: AdminText(context.l10n.addCategory),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => setDialog(() {}),
                onSubmitted: (_) => Navigator.pop(context, controller.text),
                decoration: InputDecoration(
                  labelText: context.l10n.name,
                  hintText: context.l10n.eGRealEstate,
                ),
              ),
              SizedBox(height: context.space(12)),
              if (slug(controller.text).isNotEmpty)
                Chip(
                  avatar: Icon(AppIcons.tag, size: context.iconSize(18)),
                  label: AdminText(slug(controller.text)),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: AdminText(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: slug(controller.text).isEmpty
                  ? null
                  : () => Navigator.pop(context, controller.text),
              child: AdminText(context.l10n.add2),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (value == null) return;
    final id = slug(value);
    if (id.isEmpty) return;
    await state.widget.onDirectAction('settings', 'update', {
      'categories': <String>{...enabled, id}.toList(),
    });
  }
