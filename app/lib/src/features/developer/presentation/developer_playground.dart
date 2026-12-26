import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_text.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import '../../../core/utils/json_read.dart';

class Models extends Loaded {
  const Models({required super.service});
  @override
  State<Models> createState() => _ModelsState();
}

class _ModelsState extends LoadedState<Models> {
  final search = TextEditingController();
  String type = 'all';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Future<Json> fetch() => widget.service.developer('models');

  static String price(Json line) {
    final usd = asJsonNum(line['units']) / ledgerUnitsPerUsd;
    final text = usd >= 1
        ? usd.toStringAsFixed(2)
        : compactDecimal(usd, decimals: 8);
    return '${line['label']} \$$text / ${line['per']}';
  }

  @override
  Widget content(BuildContext context) {
    final all = asJsonMaps(data['models']);
    final types = {for (final m in all) '${m['type']}'}.toList()..sort();
    final q = search.text.toLowerCase().trim();
    final shown = all
        .where((m) =>
            (type == 'all' || m['type'] == type) &&
            (q.isEmpty ||
                '${m['id']} ${m['name']} ${m['creator']}'
                    .toLowerCase()
                    .contains(q)))
        .toList();
    return ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [
      TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              prefixIcon: const Icon(AppIcons.search),
              hintText: context.l10n.searchModels)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in ['all', ...types])
          ChoiceChip(
              label: Text(t),
              selected: type == t,
              onSelected: (_) => setState(() => type = t)),
      ]),
      const SizedBox(height: 10),
      if (shown.isEmpty) empty(context, context.l10n.noModelsMatch),
      for (final m in shown)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${m['name'] ?? m['id']}'),
          subtitle: Text([
            '${m['id']}',
            '${m['type']}',
            if (asJsonNum(m['contextWindow']) > 0)
              '${count(m['contextWindow'])} context',
            for (final e in asJsonMaps(m['endpoints']).take(1))
              for (final p in asJsonMaps(e['prices'])) price(p),
          ].join(' · ')),
          trailing: IconButton(
              tooltip: context.l10n.copyModelId,
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: '${m['id']}')),
              icon: const Icon(AppIcons.copy, size: 18)),
        ),
    ]);
  }
}

class Playground extends Loaded {
  const Playground({super.key, required super.service, required super.org});
  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends LoadedState<Playground> {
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
  Future<Json> fetch() => widget.service.developer('models');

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
            {'role': 'user', 'content': prompt.text.trim()}
          ],
        }
      });
      if (mounted) setState(() => result = r);
    } catch (e) {
      if (mounted) snack(context, '$e');
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget content(BuildContext context) {
    final chat =
        asJsonMaps(data['models']).where((m) => m['type'] == 'language').toList();
    if (model.isEmpty && chat.isNotEmpty) model = '${chat.first['id']}';
    final r = result;
    return ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [
      DeveloperCard(
        title: context.l10n.tryAModel,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (chat.isEmpty)
            empty(context, context.l10n.noLanguageModelIsOfferedYet)
          else
            DropdownButtonFormField<String>(
              initialValue: model,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: context.l10n.model, border: const OutlineInputBorder()),
              items: [
                for (final m in chat)
                  DropdownMenuItem(
                      value: '${m['id']}',
                      child: Text('${m['name'] ?? m['id']}',
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => model = v ?? model),
            ),
          const SizedBox(height: 12),
          TextField(
              controller: prompt,
              minLines: 3,
              maxLines: 10,
              decoration: InputDecoration(
                  labelText: context.l10n.message2, border: const OutlineInputBorder())),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: running || chat.isEmpty ? null : _run,
              icon: running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(AppIcons.play),
              label: Text(context.l10n.run)),
          const SizedBox(height: 6),
          Text(context.l10n.chargedToThisOrganizationLikeAny,
              style: TextStyle(
                  fontSize: AppText.small,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      ),
      if (r != null)
        DeveloperCard(
          title: '${r['model'] ?? model}',
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ('${r['error'] ?? ''}'.isNotEmpty)
              Text('${r['error']}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error))
            else
              SelectableText('${r['text'] ?? ''}'),
            const SizedBox(height: 10),
            Text(
                context.l10n.inOutMs(count(r['tokensIn']), count(r['tokensOut']), usd(r['cost']), "${r['latencyMs']}"),
                style: TextStyle(
                    fontSize: AppText.small,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
    ]);
  }
}
