import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';

class Models extends DeveloperPage {
  const Models({super.key});
  @override
  ConsumerState<Models> createState() => _ModelsState();
}

class _ModelsState extends DeveloperPageState<Models> {
  final search = TextEditingController();
  String type = 'all';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  DeveloperRead get read => developerModelsProvider;

  static String price(Json line) {
    final usd = asJsonNum(line['units']) / ledgerUnitsPerUsd;
    final text = usd >= 1 ? usd.toStringAsFixed(2) : compactDecimal(usd, decimals: 8);
    return isolated('${line['label']} \$$text / ${line['per']}');
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final all = asJsonMaps(data['models']);
    final types = {for (final m in all) '${m['type']}'}.toList()..sort();
    final q = search.text.toLowerCase().trim();
    final shown = [
      for (final m in all)
        if ((type == 'all' || m['type'] == type) &&
            (q.isEmpty || '${m['id']} ${m['name']} ${m['creator']}'.toLowerCase().contains(q)))
          m,
    ];
    return [
      DeveloperStack([
        ConsoleSearchField(controller: search, hint: l10n.searchModels, onChanged: (_) => setState(() {})),
        if (types.length > 1)
          ConsoleFilters<String>(
            options: [
              ConsoleFilter('all', l10n.all, count: all.length),
              for (final t in types)
                ConsoleFilter(t, wordOf(context, t), count: all.where((m) => m['type'] == t).length),
            ],
            selected: type,
            onSelected: (t) => setState(() => type = t),
          ),
        ListCard(
          children: [
            if (shown.isEmpty) ConsoleEmpty(l10n.noModelsMatch, '', icon: AppIcons.brain),
            for (final m in shown)
              ConsoleRow(
                leading: const IconTile(AppIcons.brain),
                title: '${m['name'] ?? m['id']}',
                subtitle: [
                  '${m['id']}',
                  if (asJsonNum(m['contextWindow']) > 0) l10n.developerContext(count(m['contextWindow'])),
                  for (final e in asJsonMaps(m['endpoints']).take(1))
                    for (final p in asJsonMaps(e['prices'])) price(p),
                ].join(' · '),
                actions: [copyAction(l10n.copyModelId, '${m['id']}')],
              ),
          ],
        ),
      ]),
    ];
  }
}

class Playground extends DeveloperPage {
  const Playground({super.key, required super.org});
  @override
  ConsumerState<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends DeveloperPageState<Playground> {
  final prompt = TextEditingController();
  String model = '';
  bool running = false;
  Json? result;

  @override
  void dispose() {
    prompt.dispose();
    super.dispose();
  }

  @override
  DeveloperRead get read => developerModelsProvider;

  Future<void> _run() async {
    if (model.isEmpty || prompt.text.trim().isEmpty) return;
    setState(() {
      running = true;
      result = null;
    });
    try {
      final r = await call('run', {
        'request': {
          'type': 'language',
          'model': model,
          'messages': [
            {'role': 'user', 'content': prompt.text.trim()},
          ],
        },
      });
      if (mounted) setState(() => result = r);
    } catch (e) {
      say(errorText(e));
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final chat = [
      for (final m in asJsonMaps(data['models']))
        if (m['type'] == 'language') m,
    ];
    if (chat.isEmpty) {
      return [
        ListCard(children: [ConsoleEmpty(l10n.noLanguageModelIsOfferedYet, '', icon: AppIcons.flaskConical)]),
      ];
    }
    if (model.isEmpty) model = '${chat.first['id']}';
    final r = result;
    final failed = '${r?['error'] ?? ''}';
    return [
      ConsoleSection(
        title: l10n.tryAModel,
        subtitle: l10n.chargedToThisOrganizationLikeAny,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space(16),
          children: [
            AppChoiceField<String>(
              label: l10n.model,
              choices: [for (final m in chat) AppChoice('${m['id']}', '${m['name'] ?? m['id']}')],
              value: model,
              onChanged: (v) => setState(() => model = v),
            ),
            AppTextField(controller: prompt, label: l10n.message2, lines: 3, maxLines: 10),
            ConsoleChoices([
              FilledButton.icon(
                onPressed: running ? null : _run,
                icon: Icon(AppIcons.play, size: context.iconSize(18)),
                label: Text(running ? l10n.running : l10n.run),
              ),
            ]),
          ],
        ),
      ),
      if (r != null)
        ConsoleSection(
          title: '${r['model'] ?? model}',
          subtitle: l10n.inOutMs(count(r['tokensIn']), count(r['tokensOut']), usd(r['cost']), "${r['latencyMs']}"),
          child: failed.isNotEmpty
              ? SelectableText(
                  failed,
                  style: TextStyle(color: context.palette.danger, fontSize: context.text.body),
                )
              : SelectableText(
                  '${r['text'] ?? ''}',
                  style: TextStyle(color: context.palette.ink, fontSize: context.text.body, height: 1.5),
                ),
        ),
    ];
  }
}
