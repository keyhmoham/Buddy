import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import 'admin_format.dart';
import 'admin_model_editors.dart';
import 'admin_page_host.dart';

Widget modelsPage(AdminPageHostState host) {
  final response = asJsonMap(host.widget.results['llm.llm_providers_list']).isNotEmpty
      ? asJsonMap(host.widget.results['llm.llm_providers_list'])
      : asJsonMap(host.widget.results['llm.llm_models']);
  final providers = asJsonMaps(response['providers']);
  final models = <Map<String, dynamic>>[];
  for (final provider in providers) {
    for (final raw in asJsonMaps(provider['models'])) {
      models.add({...raw, '_provider': provider});
    }
  }
  final q = host.search.text.trim().toLowerCase();
  final shown = models.where((m) {
    final provider = asJsonMap(m['_provider']);
    final matches = switch (host.filter) {
      'all' => true,
      'unpriced' => m['unpriced'] == true,
      'disabled' => m['disabled'] == true,
      _ => '${provider['id']}' == host.filter || modelPurpose(m).toLowerCase() == host.filter,
    };
    return matches && (q.isEmpty || '${provider['name']} ${m['id']} ${m['name']}'.toLowerCase().contains(q));
  }).toList();
  final palette = chartPalette(host.context);
  final purposeColor = {for (var i = 0; i < modelKinds.length; i++) modelKinds[i].$2: palette[i % palette.length]};
  final present = [
    for (final k in modelKinds)
      if (models.any((m) => modelPurpose(m) == k.$2)) k.$2,
  ];
  final unpriced = models.where((m) => m['unpriced'] == true).length;
  final disabled = models.where((m) => m['disabled'] == true).length;
  final vercel = providers.where((p) => '${p['kind']}' == 'vercel').toList();
  return host.listPage(
    overview: ConsoleGrid(
      maxColumns: 2,
      minTileWidth: 340,
      children: [
        ConsoleSection(
          title: host.context.l10n.modelsByPurpose,
          child: DonutPanel(
            size: 132,
            center: '${models.length}',
            caption: 'models',
            slices: [
              for (final purpose in present)
                ChartSlice(
                  purpose,
                  models.where((m) => modelPurpose(m) == purpose).length.toDouble(),
                  purposeColor[purpose]!,
                ),
            ],
          ),
        ),
        ConsoleSection(
          title: host.context.l10n.outputPricePer1mTokens,
          child: BarList(
            maxItems: 5,
            empty: host.context.l10n.noPricedModelsYet,
            items: [
              for (final m in models)
                ChartSlice(
                  '${m['name'] ?? m['id']}',
                  asJsonNum(m['output_price']),
                  purposeColor[modelPurpose(m)]!,
                  display: modelPrice(m['output_price']),
                ),
            ],
          ),
        ),
      ],
    ),
    children: [
      host.searchBar(
        host.context.l10n.searchProviderOrModel,
        actions: [
          if (vercel.isNotEmpty)
            PageAction(host.context.l10n.importFromVercel, AppIcons.download, () => importVercel(host, vercel)),
          PageAction(
            host.context.l10n.addModel,
            AppIcons.plus,
            providers.isEmpty ? null : () => showModel(host, providers),
            main: true,
          ),
        ],
      ),
      SizedBox(height: host.context.space(12)),
      ConsoleFilters<String>(
        selected: host.filter,
        onSelected: (v) => host.update(() => host.filter = v),
        options: [
          ConsoleFilter('all', host.context.l10n.all, count: models.length),
          for (final purpose in present)
            ConsoleFilter(
              purpose.toLowerCase(),
              purpose,
              count: models.where((m) => modelPurpose(m) == purpose).length,
            ),
          if (unpriced > 0) ConsoleFilter('unpriced', host.context.l10n.needsAPrice, count: unpriced),
          if (disabled > 0) ConsoleFilter('disabled', host.context.l10n.disabled, count: disabled),
          for (final p in providers) ConsoleFilter('${p['id']}', '${p['name']}', icon: AppIcons.hub),
        ],
      ),
      SizedBox(height: host.context.space(14)),
      ConsoleTable(
        empty: providers.isEmpty ? host.context.l10n.addAProviderFirstThenAdd : host.context.l10n.noModelsMatch,
        columns: [
          ConsoleColumn(host.context.l10n.provider, width: 180),
          ConsoleColumn(host.context.l10n.model, width: 260),
          ConsoleColumn(host.context.l10n.purpose, width: 130),
          ConsoleColumn(host.context.l10n.price, width: 260, align: TextAlign.end),
          ConsoleColumn(host.context.l10n.actions, width: 170, align: TextAlign.end),
        ],
        rows: [
          for (final m in shown)
            [
              Row(
                children: [
                  Icon(
                    asJsonMap(m['_provider'])['enabled'] == false ? AppIcons.cloudOff : AppIcons.cloudCheck,
                    size: host.context.iconSize(18),
                    color: asJsonMap(m['_provider'])['enabled'] == false
                        ? Theme.of(host.context).colorScheme.onSurfaceVariant
                        : AppColors.successOf(host.context),
                  ),
                  SizedBox(width: host.context.space(8)),
                  Expanded(
                    child: primaryCell(
                      '${asJsonMap(m['_provider'])['name']}',
                      asJsonMap(m['_provider'])['enabled'] == false ? 'disabled' : 'enabled',
                    ),
                  ),
                ],
              ),
              primaryCell(
                '${m['name'] ?? m['id']}',
                [
                  if (m['name'] != null) '${m['id']}',
                  if (m['disabled'] == true) 'disabled',
                  if ('${m['source'] ?? ''}'.isNotEmpty)
                    m['markup'] is num
                        ? 'from ${m['source']} +${compactDecimal(asJsonNum(m['markup']))}%'
                        : m['unpriced'] == true
                        ? 'from ${m['source']}'
                        : 'from ${m['source']}, priced by hand',
                ].join(' · '),
              ),
              AppTag(modelPurpose(m), color: purposeColor[modelPurpose(m)]),
              ConsoleText(
                modelPriceText(m),
                textAlign: TextAlign.end,
                style: m['unpriced'] == true
                    ? TextStyle(color: AppColors.warningOf(host.context), fontWeight: host.context.weight(700))
                    : null,
              ),
              RowActions([
                RowAction(
                  m['disabled'] == true ? host.context.l10n.enableModel : host.context.l10n.disableModel,
                  m['disabled'] == true ? AppIcons.eyeOff : AppIcons.eye,
                  () => setModelDisabled(host, m, m['disabled'] != true),
                ),
                RowAction(
                  host.context.l10n.editModel,
                  AppIcons.pencil,
                  () => showModel(host, providers, provider: asJsonMap(m['_provider']), model: m),
                ),
                RowAction(host.context.l10n.removeModel, AppIcons.trash2, () => removeModel(host, m), danger: true),
              ]),
            ],
        ],
      ),
    ],
  );
}

Future<void> setModelDisabled(AdminPageHostState host, Map<String, dynamic> model, bool disabled) {
  final provider = asJsonMap(model['_provider']);
  return host.widget.onDirectAction('llm', 'llm_provider_set', {
    ...provider,
    'models': [
      for (final m in asJsonMaps(provider['models']))
        if ('${m['id']}' == '${model['id']}')
          ({...m}..remove('disabled'))..addAll({if (disabled) 'disabled': true})
        else
          m,
    ],
  });
}

Future<void> importVercel(AdminPageHostState host, List<Map<String, dynamic>> vercel) async {
  final last = [
    for (final p in vercel)
      for (final m in asJsonMaps(p['models']))
        if (m['markup'] is num) asJsonNum(m['markup']),
  ];
  final picked = await showAppForm<(String, double)>(
    host.context,
    ImportVercelForm(providers: vercel, markup: last.isEmpty ? null : last.first.toDouble()),
    maxWidth: 460,
  );
  if (picked == null || !host.mounted) return;
  dynamic result;
  try {
    result = await host.widget.onDirectAction('llm', 'llm_import_vercel', {
      'provider_id': picked.$1,
      'markup': picked.$2,
    });
  } catch (_) {
    return; // The console reports the error.
  }
  await host.widget.onRefresh();
  if (!host.mounted) return;
  final r = asJsonMap(result);
  final skipped = asJsonMap(r['skipped']);
  final needPrice = stringList(r['need_price']);
  final gone = stringList(r['gone']);
  final l10n = host.context.l10n;
  String some(List<String> all) => '${all.take(8).join(', ')}${all.length > 8 ? '…' : ''}';
  await showNote(
    host.context,
    title: l10n.vercelModelsImported,
    text: l10n.dataLoose(
      l10n.addedUpdatedUnchangedAtVercelS(
        integer(r['added']),
        integer(r['updated']),
        integer(r['unchanged']),
        compactDecimal(asJsonNum(r['markup'])),
      ),
    ),
    children: [
      if (skipped.isNotEmpty)
        ConsoleText(l10n.skippedList(skipped.entries.map((e) => '${e.value} ${e.key}').join(', '))),
      if (needPrice.isNotEmpty)
        ConsoleText(
          l10n.needAPriceBeforeTheyAre(needPrice.length, some(needPrice), ''),
          style: TextStyle(color: AppColors.warningOf(host.context)),
        ),
      if (gone.isNotEmpty) ConsoleText(l10n.importedBeforeAreNoLongerListed(gone.length, some(gone), '')),
    ],
  );
}

Future<void> showModel(
  AdminPageHostState host,
  List<Map<String, dynamic>> providers, {
  Map<String, dynamic>? provider,
  Map<String, dynamic>? model,
}) async {
  final selected = provider ?? providers.firstWhere((p) => '${p['id']}' == host.filter, orElse: () => providers.first);
  await showAppForm<void>(
    host.context,
    ModelForm(
      providers: providers,
      provider: selected,
      model: model,
      onSave: (nextProvider) => host.widget.onDirectAction('llm', 'llm_provider_set', nextProvider),
    ),
  );
}

Future<void> removeModel(AdminPageHostState host, Map<String, dynamic> model) async {
  final provider = asJsonMap(model['_provider']);
  final confirmed = await askFirst(
    host.context,
    title: host.context.l10n.remove2("${model['name'] ?? model['id']}"),
    text: host.context.l10n.agentsUsingItWillFallBack("${provider['name']}"),
    action: host.context.l10n.remove,
    danger: true,
  );
  if (!confirmed) return;
  await host.widget.onDirectAction('llm', 'llm_provider_set', {
    ...provider,
    'models': asJsonMaps(provider['models']).where((item) => '${item['id']}' != '${model['id']}').toList(),
  });
}

Widget decisionPage(AdminPageHostState host) {
  final setting = asJsonMap(host.widget.results['llm.llm_decision_get']);
  final providers = asJsonMaps(setting['providers']);
  final enabled = setting['enabled'] == true;
  final providerId = '${setting['provider_id'] ?? ''}';
  final modelId = '${setting['model_id'] ?? ''}';
  return ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        settingStatus(host, setting),
        SizedBox(height: host.context.space(16)),
        ConsoleSection(
          title: host.context.l10n.fastDecisionModel,
          subtitle: host.context.l10n.appSelectionRoutingProgressAndCompletion,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSwitchCard(
                icon: AppIcons.split,
                title: enabled ? host.context.l10n.onLabel : host.context.l10n.off,
                subtitle: enabled
                    ? host.context.l10n.decisionsUseTheFastModelBelow
                    : modelId.isEmpty
                    ? host.context.l10n.pickAProviderAndModelBelow
                    : host.context.l10n.everyAgentDecidesWithItsOwn,
                value: enabled,
                onChanged: modelId.isEmpty && !enabled
                    ? null
                    : (value) => host.widget.onDirectAction(
                        'llm',
                        'llm_decision_set',
                        decisionBody(host, setting, enabled: value),
                      ),
              ),
              SizedBox(height: host.context.space(20)),
              modelPicker(
                host,
                slot: 'decision',
                providers: providers,
                providerId: providerId,
                modelId: modelId,
                modelsOf: (id) => decisionModels(host, providers, id),
                onSelect: (provider, model) => host.widget.onDirectAction(
                  'llm',
                  'llm_decision_set',
                  decisionBody(host, setting, provider: provider, model: model),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget imageModelPage(AdminPageHostState host) {
  final setting = asJsonMap(host.widget.results['llm.llm_image_get']);
  final providers = asJsonMaps(setting['providers']);
  final enabled = setting['enabled'] == true;
  final providerId = '${setting['provider_id'] ?? ''}';
  final modelId = '${setting['model_id'] ?? ''}';
  Map<String, dynamic> body({bool? on, String? provider, String? model}) => {
    'enabled': on ?? enabled,
    'provider_id': provider ?? providerId,
    'model_id': model ?? modelId,
  };
  List<Map<String, dynamic>> imageModels(String id) => asJsonMaps(
    providers.cast<Map<String, dynamic>?>().firstWhere((p) => '${p?['id']}' == id, orElse: () => null)?['image_models'],
  );
  return ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        settingStatus(host, setting),
        SizedBox(height: host.context.space(16)),
        ConsoleSection(
          title: host.context.l10n.imageModel,
          subtitle: host.context.l10n.agentsMakeImagesThroughThePlatform,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSwitchCard(
                icon: AppIcons.image,
                title: enabled ? host.context.l10n.onLabel : host.context.l10n.off,
                subtitle: enabled
                    ? host.context.l10n.imagesAreMadeWithTheModel
                    : modelId.isEmpty
                    ? host.context.l10n.pickAProviderAndModelBelow2
                    : host.context.l10n.agentsCannotMakeImages,
                value: enabled,
                onChanged: modelId.isEmpty && !enabled
                    ? null
                    : (value) => host.widget.onDirectAction('llm', 'llm_image_set', body(on: value)),
              ),
              SizedBox(height: host.context.space(20)),
              modelPicker(
                host,
                slot: 'image',
                providers: providers,
                providerId: providerId,
                modelId: modelId,
                modelsOf: imageModels,
                onSelect: (provider, model) =>
                    host.widget.onDirectAction('llm', 'llm_image_set', body(provider: provider, model: model)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget modelPicker(
  AdminPageHostState host, {
  required String slot,
  required List<Map<String, dynamic>> providers,
  required String providerId,
  required String modelId,
  required List<Map<String, dynamic>> Function(String providerId) modelsOf,
  required void Function(String providerId, String modelId) onSelect,
  bool allowNone = false,
}) {
  final picked = host.pickedProvider[slot];
  final shownProvider = picked ?? providerId;
  final models = modelsOf(shownProvider);
  final shownModel = picked != null ? '' : modelId;
  List<AppChoice<String>> choices(List<Map<String, dynamic>> options, String value, IconData icon) => [
    for (final o in options) AppChoice('${o['id']}', '${o['name'] ?? o['id']}', icon: icon),
    if (value.isNotEmpty && !options.any((o) => '${o['id']}' == value))
      AppChoice(value, '$value (unavailable)', icon: AppIcons.warning),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppChoiceField<String>(
        label: host.context.l10n.provider,
        value: shownProvider,
        onChanged: (v) {
          if (v == shownProvider) return;
          final offered = modelsOf(v);
          if (v.isEmpty || offered.isNotEmpty) {
            host.update(() => host.pickedProvider.remove(slot));
            onSelect(v, v.isEmpty ? '' : '${offered.first['id']}');
          } else {
            host.update(() => host.pickedProvider[slot] = v);
          }
        },
        choices: [
          if (allowNone) AppChoice('', host.context.l10n.noneNotUsed, icon: AppIcons.circleMinus),
          ...choices(providers, shownProvider, AppIcons.hub),
        ],
      ),
      if (shownProvider.isNotEmpty) ...[
        SizedBox(height: host.context.space(18)),
        AppChoiceField<String>(
          label: host.context.l10n.model,
          hint: models.isEmpty ? host.context.l10n.thisProviderOffersNoModelFor : null,
          value: shownModel,
          onChanged: (v) {
            if (v == shownModel) return;
            host.update(() => host.pickedProvider.remove(slot));
            onSelect(shownProvider, v);
          },
          choices: choices(models, shownModel, AppIcons.brain),
        ),
      ],
    ],
  );
}

Widget memoryModelsPage(AdminPageHostState host) {
  final setting = asJsonMap(host.widget.results['llm.llm_memory_get']);
  final providers = asJsonMaps(setting['providers']);
  return ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        settingStatus(host, setting),
        SizedBox(height: host.context.space(16)),
        memorySlot(
          host,
          title: host.context.l10n.memoryChatModel,
          icon: AppIcons.notebookPen,
          hint: host.context.l10n.readsEachFinishedConversationAndWrites,
          providers: providers,
          setting: setting,
          providerKey: 'chat_provider_id',
          modelKey: 'chat_model_id',
          listKey: 'chat_models',
          active: setting['chat_active'],
        ),
        SizedBox(height: host.context.space(16)),
        memorySlot(
          host,
          title: host.context.l10n.embeddingModel,
          icon: AppIcons.chartScatter,
          hint: host.context.l10n.turnsMemoriesIntoVectorsSoAgents,
          providers: providers,
          setting: setting,
          providerKey: 'embedding_provider_id',
          modelKey: 'embedding_model_id',
          listKey: 'embedding_models',
          active: setting['embedding_active'],
          confirm: true,
        ),
        SizedBox(height: host.context.space(14)),
        ConsoleText(host.context.l10n.projectsPayForMemoryTokenUse, style: host.muted()),
      ],
    ),
  );
}

Widget memorySlot(
  AdminPageHostState host, {
  required String title,
  required IconData icon,
  required String hint,
  required List<Map<String, dynamic>> providers,
  required Map<String, dynamic> setting,
  required String providerKey,
  required String modelKey,
  required String listKey,
  dynamic active,
  bool confirm = false,
}) {
  final providerId = '${setting[providerKey] ?? ''}';
  List<Map<String, dynamic>> modelsOf(String id) {
    final provider = providers.cast<Map<String, dynamic>?>().firstWhere((p) => '${p?['id']}' == id, orElse: () => null);
    return asJsonMaps(provider?[listKey] ?? provider?['models']);
  }

  Future<void> save(Map<String, dynamic> body) async {
    if (confirm &&
        !await host.showConfirm(
          host.context.l10n.reIndexEveryProject,
          host.context.l10n.changingTheEmbeddingModelRebuildsEvery,
          host.context.l10n.changeModel,
        )) {
      return;
    }
    await host.widget.onDirectAction('llm', 'llm_memory_set', body);
  }

  return ConsoleSection(
    title: title,
    subtitle: hint,
    trailing: active == null ? null : ConsoleStatus(active == true ? 'active' : 'off'),
    child: modelPicker(
      host,
      slot: providerKey,
      allowNone: true,
      providers: providers,
      providerId: providerId,
      modelId: '${setting[modelKey] ?? ''}',
      modelsOf: modelsOf,
      onSelect: (provider, model) => save({...memoryBody(host, setting), providerKey: provider, modelKey: model}),
    ),
  );
}

Widget settingStatus(AdminPageHostState host, Map<String, dynamic> setting) {
  final scheme = Theme.of(host.context).colorScheme;
  final active = setting['active'] == true;
  final partly = !active && (setting['chat_active'] == true || setting['embedding_active'] == true);
  final color = active
      ? AppColors.successOf(host.context)
      : partly
      ? AppColors.warningOf(host.context)
      : scheme.onSurfaceVariant;
  return Container(
    width: double.infinity,
    padding: host.context.insets(const EdgeInsets.all(18)),
    decoration: ShapeDecoration(
      color: color.withValues(alpha: .12),
      shape: host.context.style.shape(AppShape.innerOf(host.context)),
    ),
    child: Row(
      children: [
        Icon(
          active
              ? AppIcons.circleCheck
              : partly
              ? AppIcons.timer
              : AppIcons.circlePause,
          color: color,
          size: host.context.iconSize(28),
        ),
        SizedBox(width: host.context.space(14)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConsoleText(
                active
                    ? host.context.l10n.inEffect
                    : partly
                    ? host.context.l10n.partlyInEffect
                    : host.context.l10n.notInEffect,
                style: TextStyle(fontSize: host.context.text.lead, fontWeight: host.context.weight(700)),
              ),
              SizedBox(height: host.context.space(2)),
              ConsoleText('${setting['status'] ?? 'No status from the node.'}', style: host.muted()),
            ],
          ),
        ),
      ],
    ),
  );
}

Map<String, dynamic> decisionBody(
  AdminPageHostState host,
  Map<String, dynamic> setting, {
  bool? enabled,
  String? provider,
  String? model,
}) => {
  'enabled': enabled ?? setting['enabled'] == true,
  'provider_id': provider ?? setting['provider_id'] ?? '',
  'model_id': model ?? setting['model_id'] ?? '',
};

Map<String, dynamic> memoryBody(AdminPageHostState host, Map<String, dynamic> setting) => {
  'chat_provider_id': setting['chat_provider_id'] ?? '',
  'chat_model_id': setting['chat_model_id'] ?? '',
  'embedding_provider_id': setting['embedding_provider_id'] ?? '',
  'embedding_model_id': setting['embedding_model_id'] ?? '',
};

List<Map<String, dynamic>> decisionModels(
  AdminPageHostState host,
  List<Map<String, dynamic>> providers,
  String providerId,
) {
  final provider = providers.cast<Map<String, dynamic>?>().firstWhere(
    (p) => '${p?['id']}' == providerId,
    orElse: () => null,
  );
  return asJsonMaps(provider?['decision_models'] ?? provider?['models']);
}
