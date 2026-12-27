
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/admin_reads.dart';
import 'admin_calls.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

class ProjectDialog extends ConsumerStatefulWidget {
  const ProjectDialog({super.key, required this.project, required this.onAction});
  final Map<String, dynamic> project;
  final AdminAction onAction;
  @override
  ConsumerState<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends ConsumerState<ProjectDialog> {
  int tab = 0;

  late final String _id = '${widget.project['id'] ?? widget.project['space_id'] ?? ''}';

  /// What the list knew of the project, and on top of it what was read since.
  Map<String, dynamic> get detail => {...widget.project, ...?ref.watch(adminProjectProvider(_id)).value};

  Map<String, dynamic> get budget => asJsonMap(detail['budget']);
  dynamic get cap =>
      budget['cap'] ?? (detail['budget'] is num ? detail['budget'] : null);
  dynamic get spent =>
      detail['spent'] ?? asJsonMap(detail['usage'])['spent'] ?? budget['spent'];

  void _setBudget(String id) => widget.onAction('finance', 'budget_set', {
    'space': id,
    '_cap': cap,
    '_spent': spent,
  });

  @override
  Widget build(BuildContext context) {
    ref.listen(adminProjectProvider(_id), tellFailure);
    if (tab == 3) ref.listen(adminFilesProvider(_id), tellFailure);
    final id = '${detail['id'] ?? widget.project['id']}';
    final name = '${detail['name'] ?? widget.project['name'] ?? 'Project'}';
    return DetailFrame(
      title: name,
      subtitle: id,
      avatar: AppAvatar(
        name,
        size: 44,
        icon: AppIcons.folder,
        avatar: avatarOf(detail).isNotEmpty
            ? avatarOf(detail)
            : avatarOf(widget.project)),
      tabs: const [
        ('Overview', AppIcons.layoutDashboard),
        ('Machine', AppIcons.monitor),
        ('Cost', AppIcons.piggyBank),
        ('Storage', AppIcons.folderOpen),
        ('Logs', AppIcons.receiptText),
        ('People', AppIcons.people),
      ],
      tab: tab,
      onTab: (value) => setState(() => tab = value),
      onRefresh: () => ref
        ..invalidate(adminProjectProvider(_id))
        ..invalidate(adminWorkProvider(_id))
        ..invalidate(adminFilesProvider(_id)),
      loading: ref.watch(adminProjectProvider(_id).select((read) => read.isLoading && !read.hasValue)),
      menu: AppPopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'budget') _setBudget(id);
          if (value == 'delete') {
            widget.onAction('spaces', 'space_delete', {
              'space': id,
              '_name': name,
            });
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'budget',
            child: ListTile(
              leading: const Icon(AppIcons.piggyBank),
              title: AdminText(context.l10n.setBudget),
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: const Icon(AppIcons.trash2),
              title: AdminText(context.l10n.deleteProject),
            ),
          ),
        ],
      ),
      child: switch (tab) {
        0 => _overview(),
        1 => _machine(id),
        2 => _cost(id),
        3 => _files(),
        4 => _work(),
        _ => _people(),
      },
    );
  }

  Widget _overview() {
    final machine = asJsonMap(detail['machine']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          children: [
            AdminStatCard(
              label: context.l10n.machine,
              value: '${machine['state'] ?? 'none'}',
              hint: '${machine['provider'] ?? ''}',
              icon: AppIcons.monitor,
              tone: adminToneColor(
                context,
                adminTone('${machine['state'] ?? 'none'}'),
              ),
            ),
            AdminStatCard(
              label: context.l10n.agents,
              value: '${detail['agents'] ?? asJsonList(detail['workers']).length}',
              icon: AppIcons.bot,
              tone: AppColors.cyanOf(context),
            ),
            AdminStatCard(
              label: context.l10n.rooms,
              value: '${asJsonList(detail['rooms']).length}',
              icon: AppIcons.messagesSquare,
              tone: AppColors.successOf(context),
            ),
            AdminStatCard(
              label: context.l10n.budget,
              value: asJsonNum(cap) == 0 ? context.l10n.noLimit2 : credits(cap),
              hint: context.l10n.spent2(credits(spent)),
              progress: asJsonNum(cap) == 0
                  ? null
                  : asJsonNum(spent) / asJsonNum(cap),
              icon: AppIcons.piggyBank,
              tone: AppColors.warningOf(context),
            ),
          ],
        ),
        SizedBox(height: context.space(16)),
        AdminSectionCard(
          title: context.l10n.project,
          icon: AppIcons.info,
          child: Column(
            children: [
              AdminKeyValue(context.l10n.owner, owner(detail)),
              AdminKeyValue(context.l10n.created, adminDate(detail['created_at'])),
              AdminKeyValue(context.l10n.updated2, adminDate(detail['updated_at'])),
              AdminKeyValue(context.l10n.projectId2, '${detail['id']}', mono: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _machine(String id) {
    final machine = asJsonMap(detail['machine']);
    const ops = [
      ('status', 'Check state', 'Ask the provider', AppIcons.info),
      (
        'provision',
        'Start',
        'Create or wake it',
        AppIcons.power,
      ),
      ('keepalive', 'Keep awake', 'Reset the idle timer', AppIcons.coffee),
      ('sleep', 'Sleep', 'Stop billing; keep files', AppIcons.moon),
      (
        'replace',
        'Replace',
        'Fresh machine from the image',
        AppIcons.refreshCw,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionCard(
          title: context.l10n.computer,
          icon: AppIcons.monitor,
          trailing: AdminStatusPill('${machine['state'] ?? 'none'}'),
          child: Column(
            children: [
              AdminKeyValue(
                context.l10n.providerId2,
                '${machine['id'] ?? machine['sandbox_id'] ?? ''}',
                mono: true,
              ),
              AdminKeyValue(context.l10n.started, adminDate(machine['started_at'])),
              AdminKeyValue(context.l10n.lastActive, adminDate(machine['last_active_at'])),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        AdminGrid(
          minTileWidth: 200,
          maxColumns: 5,
          children: [
            for (final (op, label, hint, icon) in ops)
              ActionTile(
                icon: icon,
                title: label,
                subtitle: hint,
                tone: op == 'replace' || op == 'sleep'
                    ? AppColors.warningOf(context)
                    : null,
                onTap: () => widget.onAction('spaces', 'computer', {
                  'space': id,
                  'operation': op,
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _cost(String id) {
    final limit = asJsonNum(cap);
    final used = asJsonNum(spent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionCard(
          title: context.l10n.budgetAndSpend,
          icon: AppIcons.piggyBank,
          trailing: FilledButton.tonalIcon(
            onPressed: () => _setBudget(id),
            icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
            label: AdminText(context.l10n.setBudget),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gauge = AdminGauge(
                value: limit == 0 ? 0 : used / limit,
                label: limit == 0 ? context.l10n.noLimit : context.l10n.ofBudget,
                display: limit == 0 ? '∞' : null,
              );
              final facts = Column(
                children: [
                  AdminKeyValue(
                    context.l10n.budgetCap,
                    limit == 0 ? 'No limit' : credits(cap),
                  ),
                  AdminKeyValue(context.l10n.spent, credits(spent)),
                  AdminKeyValue(
                    context.l10n.remaining,
                    limit == 0
                        ? '—'
                        : credits(budget['remaining'] ?? (limit - used)),
                  ),
                ],
              );
              if (constraints.maxWidth < 480) {
                return Column(
                  children: [gauge, SizedBox(height: context.space(12)), facts],
                );
              }
              return Row(
                children: [
                  gauge,
                  SizedBox(width: context.space(24)),
                  Expanded(child: facts),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _files() => AdminDataTable(
    empty: context.l10n.noProjectFiles,
    columns: [
      AdminTableColumn(context.l10n.path, width: 420),
      AdminTableColumn(context.l10n.size, width: 120, align: TextAlign.end),
      AdminTableColumn(context.l10n.modified, width: 160),
    ],
    rows: [
      for (final f in ref.watch(adminFilesProvider(_id)).value ?? const <Map<String, dynamic>>[])
        [
          Row(
            children: [
              Icon(
                '${f['type'] ?? ''}' == 'dir' || f['is_dir'] == true
                    ? AppIcons.folder
                    : AppIcons.file,
                size: context.iconSize(18),
              ),
              SizedBox(width: context.space(8)),
              Expanded(child: AdminText('${f['path'] ?? f['name']}')),
            ],
          ),
          AdminText(bytes(f['size']), textAlign: TextAlign.end),
          AdminText(adminDate(f['modified_at'] ?? f['updated_at'])),
        ],
    ],
  );
  Widget _work() {
    final read = ref.watch(adminWorkProvider(_id));
    final log = read.value;
    if (log == null) {
      if (read.isLoading) return const SkeletonList(itemCount: 4);
      return AdminEmptyState('Could not load', '${read.error}', icon: AppIcons.cloudOff);
    }
    final scheme = Theme.of(context).colorScheme;
    final runs = asJsonMaps(log['runs']);
    final usage = asJsonMaps(log['usage_events']);
    final memory = asJsonMaps(log['memory_events']);
    String ms(dynamic v) {
      final n = asJsonNum(v);
      return n >= 1000
          ? '${(n / 1000).toStringAsFixed(1)} s'
          : '${n.round()} ms';
    }

    String took(Map<String, dynamic> run) {
      final start = DateTime.tryParse('${run['started_at'] ?? ''}');
      final end = DateTime.tryParse('${run['ended_at'] ?? ''}');
      if (start == null ||
          end == null ||
          start.year < 2000 ||
          end.year < 2000) {
        return '';
      }
      return context.l10n.took(ms(end.difference(start).inMilliseconds));
    }

    Widget heading(String text) => Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(4, 18, 4, 8)),
      child: AdminText(
        text,
        style: SectionTitle.styleOf(context),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(inlineText(context, 'Runs', 'اجراها')),
        if (runs.isEmpty)
          AdminEmptyState(
            context.l10n.noRuns,
            context.l10n.agentWorkInThisProjectShows,
            icon: AppIcons.receiptText,
          )
        else
          for (final run in runs)
            ExpansionTile(
              shape: context.style.shape(AppShape.controlOf(context)),
              collapsedShape: context.style.shape(AppShape.controlOf(context)),
              title: AdminText(
                [
                  stringList(run['agents']).isNotEmpty
                      ? stringList(run['agents']).join(', ')
                      : context.l10n.run,
                  if ('${run['actor'] ?? ''}'.isNotEmpty) context.l10n.by("${run['actor']}"),
                ].join(' · '),
                style: TextStyle(fontWeight: context.weight(700)),
              ),
              subtitle: AdminText(
                '${adminDate(run['created_at'])}${took(run)} · ${'${run['prompt'] ?? ''}'.replaceAll('\n', ' ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: AdminStatusPill('${run['status'] ?? '—'}'),
              childrenPadding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 14)),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ('${run['error'] ?? ''}'.isNotEmpty)
                  AdminKeyValue(context.l10n.error, '${run['error']}'),
                if (asJsonMaps(run['spans']).isNotEmpty) ...[
                  SizedBox(height: context.space(6)),
                  AdminText(
                    context.l10n.whereTheTimeWent,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  for (final s in asJsonMaps(run['spans']))
                    AdminKeyValue(
                      '${s['name']}',
                      '${ms(s['ms'])}${'${s['detail'] ?? ''}'.isEmpty ? '' : ' · ${s['detail']}'}',
                    ),
                ],
                SizedBox(height: context.space(6)),
                for (final e in asJsonMaps(run['events']))
                  Padding(
                    padding: context.insets(const EdgeInsets.only(bottom: 6)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AdminText(
                          '${e['sender'] ?? '—'} · ${e['kind'] == '' || e['kind'] == null ? 'message' : e['kind']} · ${adminDate(e['created_at'])}',
                          style: TextStyle(
                            fontSize: context.text.small,
                            fontWeight: context.weight(700),
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        KeyedSubtree(
                          key: PageStorageKey<String>('event:${e['id']}'),
                          child: SelectableText(
                            '${e['body'] ?? ''}',
                            maxLines: 8,
                            style: TextStyle(fontSize: context.text.label),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        heading(context.l10n.meteredUsage),
        AdminDataTable(
          empty: context.l10n.noMeteredUsage,
          columns: [
            AdminTableColumn(context.l10n.time, width: 150),
            AdminTableColumn(context.l10n.agent, width: 150),
            AdminTableColumn(context.l10n.model, width: 200),
            AdminTableColumn(context.l10n.usage, width: 320),
            AdminTableColumn(context.l10n.cost, width: 100, align: TextAlign.end),
          ],
          rows: [
            for (final u in usage)
              [
                AdminText(adminDate(u['created_at'])),
                AdminText('${u['bot_name'] ?? '—'}'),
                primaryCell('${u['model'] ?? '—'}', '${u['provider'] ?? ''}'),
                AdminText(
                  [
                    if ('${u['summary'] ?? ''}'.isNotEmpty) '${u['summary']}',
                    if (integer(u['decision_in']) +
                            integer(u['decision_out']) >
                        0)
                      context.l10n.decisionsInOut(compact(u['decision_in']), compact(u['decision_out'])),
                    if (integer(u['image_count']) > 0)
                      '${integer(u['image_count'])} image(s)${'${u['image_model'] ?? ''}'.isEmpty ? '' : ' with ${u['image_model']}'}',
                  ].join(' · '),
                ),
                AdminText(money(u['cost']), textAlign: TextAlign.end),
              ],
          ],
        ),
        heading(inlineText(context, 'Memory', 'حافظه')),
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 8)),
          child: AdminText(
            context.l10n.theAgentsMemoryIsChargedTo,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ),
        AdminDataTable(
          empty: context.l10n.noMemoryChargesYet,
          columns: [
            AdminTableColumn(context.l10n.time, width: 150),
            AdminTableColumn(context.l10n.tokens, width: 140, align: TextAlign.end),
            AdminTableColumn(
              context.l10n.ofWhichInput,
              width: 140,
              align: TextAlign.end,
            ),
            AdminTableColumn(context.l10n.cost, width: 100, align: TextAlign.end),
          ],
          rows: [
            for (final m in memory)
              [
                AdminText(adminDate(m['created_at'])),
                AdminText(compact(m['tokens']), textAlign: TextAlign.end),
                AdminText(compact(m['tokens_in']), textAlign: TextAlign.end),
                AdminText(money(m['cost']), textAlign: TextAlign.end),
              ],
          ],
        ),
      ],
    );
  }

  Widget _people() {
    final people = [...asJsonMaps(detail['members'])];
    if (asJsonMap(detail['owner']).isNotEmpty) {
      people.insert(0, {...asJsonMap(detail['owner']), 'role': 'owner'});
    }
    return AdminDataTable(
      empty: context.l10n.noPeopleAttachedToThisProject,
      columns: [
        AdminTableColumn(context.l10n.person, width: 260),
        AdminTableColumn(context.l10n.role, width: 150),
        AdminTableColumn(context.l10n.joined, width: 160),
      ],
      rows: [
        for (final p in people)
          [
            Row(
              children: [
                AppAvatar(displayName(p), size: 34, avatar: avatarOf(p)),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: primaryCell(
                    displayName(p),
                    '@${p['handle'] ?? shortId(p['id'])}',
                  ),
                ),
              ],
            ),
            AdminPageContentTag('${p['role'] ?? 'member'}'),
            AdminText(adminDate(p['created_at'] ?? p['joined_at'])),
          ],
      ],
    );
  }
}
