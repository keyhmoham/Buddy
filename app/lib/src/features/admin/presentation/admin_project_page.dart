import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/admin_reads.dart';
import 'admin_detail.dart';
import 'admin_editors.dart';
import 'admin_format.dart';

/// The parts of a project's page, by their names in the address.
enum ProjectTab { overview, machine, cost, storage, logs, people }

/// One project of the node, for its administrators.
class ProjectPage extends ConsumerStatefulWidget {
  const ProjectPage({super.key, required this.id, this.known = const {}, this.tab = '', this.onTab});
  final String id;

  /// What the list knew of it.
  final Map<String, dynamic> known;

  /// The part that is open, a [ProjectTab]; the first without one.
  final String tab;
  final ValueChanged<String>? onTab;
  @override
  ConsumerState<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends ConsumerState<ProjectPage> with AdminDetail {
  ProjectTab get tab => ProjectTab.values.asNameMap()[widget.tab] ?? ProjectTab.overview;

  late final String _id = widget.id;

  /// What the list knew of the project, and on top of it what was read since.
  Map<String, dynamic> get detail => {...widget.known, ...?ref.watch(adminProjectProvider(_id)).value};

  Map<String, dynamic> get budget => asJsonMap(detail['budget']);
  dynamic get cap => budget['cap'] ?? (detail['budget'] is num ? detail['budget'] : null);
  dynamic get spent => detail['spent'] ?? asJsonMap(detail['usage'])['spent'] ?? budget['spent'];

  @override
  void readAgain() => ref
    ..invalidate(adminProjectProvider(_id))
    ..invalidate(adminWorkProvider(_id))
    ..invalidate(adminFilesProvider(_id));

  void _setBudget(String id) => act('finance', 'budget_set', {'space': id, '_cap': cap, '_spent': spent});

  @override
  Widget build(BuildContext context) {
    ref.listen(adminProjectProvider(_id), tellFailure);
    if (tab == ProjectTab.storage) ref.listen(adminFilesProvider(_id), tellFailure);
    final read = ref.watch(adminProjectProvider(_id));
    if (detail.isEmpty && read.hasError) return DetailGone(error: read.error, onRetry: readAgain);
    final id = '${detail['id'] ?? _id}';
    final name = '${detail['name'] ?? widget.known['name'] ?? 'Project'}';
    return DetailFrame(
      title: name,
      subtitle: id,
      avatar: AppAvatar(
        name,
        size: 44,
        icon: AppIcons.folder,
        avatar: avatarOf(detail).isNotEmpty ? avatarOf(detail) : avatarOf(widget.known),
      ),
      tabs: [
        (context.l10n.overview, AppIcons.layoutDashboard),
        (context.l10n.machine, AppIcons.monitor),
        (context.l10n.cost, AppIcons.piggyBank),
        (context.l10n.storage, AppIcons.folderOpen),
        (context.l10n.logs, AppIcons.receiptText),
        (context.l10n.people, AppIcons.people),
      ],
      tab: tab.index,
      onTab: (value) => widget.onTab?.call(ProjectTab.values[value].name),
      onRefresh: readAgain,
      loading: read.isLoading && !read.hasValue,
      menu: AppPopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'budget') _setBudget(id);
          if (value == 'delete') {
            act('spaces', 'space_delete', {'space': id, '_name': name});
          }
        },
        itemBuilder: (_) => [
          menuItem('budget', AppIcons.piggyBank, context.l10n.setBudget),
          const PopupMenuDivider(),
          menuItem('delete', AppIcons.trash2, context.l10n.deleteProject, danger: true),
        ],
      ),
      child: switch (tab) {
        ProjectTab.overview => _overview(),
        ProjectTab.machine => _machine(id),
        ProjectTab.cost => _cost(id),
        ProjectTab.storage => _files(),
        ProjectTab.logs => _work(),
        ProjectTab.people => _people(),
      },
    );
  }

  Widget _overview() {
    final machine = asJsonMap(detail['machine']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConsoleGrid(
          children: [
            ConsoleFigure(
              label: context.l10n.machine,
              value: wordOf(context, machine['state'] ?? 'none'),
              hint: '${machine['provider'] ?? ''}',
              icon: AppIcons.monitor,
              tone: statusColor(context, statusTone('${machine['state'] ?? 'none'}')),
            ),
            ConsoleFigure(
              label: context.l10n.agents,
              value: '${detail['agents'] ?? asJsonList(detail['workers']).length}',
              icon: AppIcons.bot,
              tone: AppColors.cyanOf(context),
            ),
            ConsoleFigure(
              label: context.l10n.rooms,
              value: '${asJsonList(detail['rooms']).length}',
              icon: AppIcons.messagesSquare,
              tone: AppColors.successOf(context),
            ),
            ConsoleFigure(
              label: context.l10n.budget,
              value: asJsonNum(cap) == 0 ? context.l10n.noLimit2 : credits(cap),
              hint: context.l10n.spent2(credits(spent)),
              progress: asJsonNum(cap) == 0 ? null : asJsonNum(spent) / asJsonNum(cap),
              icon: AppIcons.piggyBank,
              tone: AppColors.warningOf(context),
            ),
          ],
        ),
        SizedBox(height: context.space(16)),
        ConsoleSection(
          title: context.l10n.project,
          child: Column(
            children: [
              ConsoleFact(context.l10n.owner, owner(detail)),
              ConsoleFact(context.l10n.created, adminDate(detail['created_at'])),
              ConsoleFact(context.l10n.updated2, adminDate(detail['updated_at'])),
              ConsoleFact(context.l10n.projectId2, '${detail['id']}', mono: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _machine(String id) {
    final machine = asJsonMap(detail['machine']);
    final ops = [
      (
        'status',
        inlineText(context, 'Check state', 'بررسی وضعیت'),
        inlineText(context, 'Ask the provider', 'پرسش از ارائه‌دهنده'),
        AppIcons.info,
      ),
      (
        'provision',
        inlineText(context, 'Start', 'شروع'),
        inlineText(context, 'Create or wake it', 'ساختن یا بیدار کردن'),
        AppIcons.power,
      ),
      (
        'keepalive',
        inlineText(context, 'Keep awake', 'بیدار نگه داشتن'),
        inlineText(context, 'Reset the idle timer', 'شروع دوباره‌ی زمان بیکاری'),
        AppIcons.coffee,
      ),
      (
        'sleep',
        inlineText(context, 'Sleep', 'خواباندن'),
        inlineText(context, 'Stop billing; keep files', 'پایان هزینه؛ فایل‌ها می‌مانند'),
        AppIcons.moon,
      ),
      (
        'replace',
        inlineText(context, 'Replace', 'جایگزینی'),
        inlineText(context, 'Fresh machine from the image', 'ماشینی تازه از نسخه‌ی پایه'),
        AppIcons.refreshCw,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConsoleSection(
          title: context.l10n.computer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConsoleStatus('${machine['state'] ?? 'none'}'),
              ConsoleFact(context.l10n.providerId2, '${machine['id'] ?? machine['sandbox_id'] ?? ''}', mono: true),
              ConsoleFact(context.l10n.started, adminDate(machine['started_at'])),
              ConsoleFact(context.l10n.lastActive, adminDate(machine['last_active_at'])),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        QuietList(
          children: [
            for (final (op, label, hint, icon) in ops)
              QuietTile(
                icon: icon,
                label: label,
                subtitle: hint,
                onTap: () => act('spaces', 'computer', {'space': id, 'operation': op}),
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
        ConsoleSection(
          title: context.l10n.budgetAndSpend,
          trailing: FilledButton.tonalIcon(
            onPressed: () => _setBudget(id),
            icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
            label: ConsoleText(context.l10n.setBudget),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gauge = ChartGauge(
                value: limit == 0 ? 0 : used / limit,
                label: limit == 0 ? context.l10n.noLimit : context.l10n.ofBudget,
                display: limit == 0 ? '∞' : null,
              );
              final facts = Column(
                children: [
                  ConsoleFact(context.l10n.budgetCap, limit == 0 ? 'No limit' : credits(cap)),
                  ConsoleFact(context.l10n.spent, credits(spent)),
                  ConsoleFact(
                    context.l10n.remaining,
                    limit == 0 ? '—' : credits(budget['remaining'] ?? (limit - used)),
                  ),
                ],
              );
              if (constraints.maxWidth < 480) {
                return Column(
                  children: [
                    gauge,
                    SizedBox(height: context.space(12)),
                    facts,
                  ],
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

  Widget _files() => ConsoleTable(
    empty: context.l10n.noProjectFiles,
    columns: [
      ConsoleColumn(context.l10n.path, width: 420),
      ConsoleColumn(context.l10n.size, width: 120, align: TextAlign.end),
      ConsoleColumn(context.l10n.modified, width: 160),
    ],
    rows: [
      for (final f in ref.watch(adminFilesProvider(_id)).value ?? const <Map<String, dynamic>>[])
        [
          Row(
            children: [
              Icon(
                '${f['type'] ?? ''}' == 'dir' || f['is_dir'] == true ? AppIcons.folder : AppIcons.file,
                size: context.iconSize(18),
              ),
              SizedBox(width: context.space(8)),
              Expanded(child: ConsoleText('${f['path'] ?? f['name']}')),
            ],
          ),
          ConsoleText(bytes(f['size']), textAlign: TextAlign.end),
          ConsoleText(adminDate(f['modified_at'] ?? f['updated_at'])),
        ],
    ],
  );
  Widget _work() {
    final read = ref.watch(adminWorkProvider(_id));
    final log = read.value;
    if (log == null) {
      if (read.isLoading) return const SkeletonList(itemCount: 4);
      return ConsoleEmpty(context.l10n.couldNotLoad, errorText(read.error!), icon: AppIcons.cloudOff);
    }
    final scheme = Theme.of(context).colorScheme;
    final runs = asJsonMaps(log['runs']);
    final usage = asJsonMaps(log['usage_events']);
    final memory = asJsonMaps(log['memory_events']);
    String ms(dynamic v) {
      final n = asJsonNum(v);
      return n >= 1000 ? '${(n / 1000).toStringAsFixed(1)} s' : '${n.round()} ms';
    }

    String took(Map<String, dynamic> run) {
      final start = DateTime.tryParse('${run['started_at'] ?? ''}');
      final end = DateTime.tryParse('${run['ended_at'] ?? ''}');
      if (start == null || end == null || start.year < 2000 || end.year < 2000) {
        return '';
      }
      return context.l10n.took(ms(end.difference(start).inMilliseconds));
    }

    Widget heading(String text) => Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(4, 18, 4, 8)),
      child: ConsoleText(text, style: SectionTitle.styleOf(context)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(inlineText(context, 'Runs', 'اجراها')),
        if (runs.isEmpty)
          ConsoleEmpty(context.l10n.noRuns, context.l10n.agentWorkInThisProjectShows, icon: AppIcons.receiptText)
        else
          for (final run in runs)
            ConsoleFold(
              title: [
                stringList(run['agents']).isNotEmpty ? stringList(run['agents']).join(', ') : context.l10n.run,
                if ('${run['actor'] ?? ''}'.isNotEmpty) context.l10n.by("${run['actor']}"),
              ].join(' · '),
              subtitle:
                  '${adminDate(run['created_at'])}${took(run)} · ${'${run['prompt'] ?? ''}'.replaceAll('\n', ' ')}',
              status: '${run['status'] ?? '—'}',
              children: [
                if ('${run['error'] ?? ''}'.isNotEmpty) ConsoleFact(context.l10n.error, '${run['error']}'),
                if (asJsonMaps(run['spans']).isNotEmpty) ...[
                  SizedBox(height: context.space(6)),
                  ConsoleText(
                    context.l10n.whereTheTimeWent,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  for (final s in asJsonMaps(run['spans']))
                    ConsoleFact(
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
                        ConsoleText(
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
        ConsoleTable(
          empty: context.l10n.noMeteredUsage,
          columns: [
            ConsoleColumn(context.l10n.time, width: 150),
            ConsoleColumn(context.l10n.agent, width: 150),
            ConsoleColumn(context.l10n.model, width: 200),
            ConsoleColumn(context.l10n.usage, width: 320),
            ConsoleColumn(context.l10n.cost, width: 100, align: TextAlign.end),
          ],
          rows: [
            for (final u in usage)
              [
                ConsoleText(adminDate(u['created_at'])),
                ConsoleText('${u['bot_name'] ?? '—'}'),
                primaryCell('${u['model'] ?? '—'}', '${u['provider'] ?? ''}'),
                ConsoleText(
                  [
                    if ('${u['summary'] ?? ''}'.isNotEmpty) '${u['summary']}',
                    if (integer(u['decision_in']) + integer(u['decision_out']) > 0)
                      context.l10n.decisionsInOut(compact(u['decision_in']), compact(u['decision_out'])),
                    if (integer(u['image_count']) > 0)
                      '${integer(u['image_count'])} image(s)${'${u['image_model'] ?? ''}'.isEmpty ? '' : ' with ${u['image_model']}'}',
                  ].join(' · '),
                ),
                ConsoleText(money(u['cost']), textAlign: TextAlign.end),
              ],
          ],
        ),
        heading(inlineText(context, 'Memory', 'حافظه')),
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 8)),
          child: ConsoleText(
            context.l10n.theAgentsMemoryIsChargedTo,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ),
        ConsoleTable(
          empty: context.l10n.noMemoryChargesYet,
          columns: [
            ConsoleColumn(context.l10n.time, width: 150),
            ConsoleColumn(context.l10n.tokens, width: 140, align: TextAlign.end),
            ConsoleColumn(context.l10n.ofWhichInput, width: 140, align: TextAlign.end),
            ConsoleColumn(context.l10n.cost, width: 100, align: TextAlign.end),
          ],
          rows: [
            for (final m in memory)
              [
                ConsoleText(adminDate(m['created_at'])),
                ConsoleText(compact(m['tokens']), textAlign: TextAlign.end),
                ConsoleText(compact(m['tokens_in']), textAlign: TextAlign.end),
                ConsoleText(money(m['cost']), textAlign: TextAlign.end),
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
    return ConsoleTable(
      empty: context.l10n.noPeopleAttachedToThisProject,
      columns: [
        ConsoleColumn(context.l10n.person, width: 260),
        ConsoleColumn(context.l10n.role, width: 150),
        ConsoleColumn(context.l10n.joined, width: 160),
      ],
      rows: [
        for (final p in people)
          [
            Row(
              children: [
                AppAvatar(displayName(p), size: 34, avatar: avatarOf(p)),
                SizedBox(width: context.space(10)),
                Expanded(child: primaryCell(displayName(p), atName(p['handle'] ?? shortId(p['id'])))),
              ],
            ),
            AppTag(wordOf(context, p['role'] ?? 'member')),
            ConsoleText(adminDate(p['created_at'] ?? p['joined_at'])),
          ],
      ],
    );
  }
}
