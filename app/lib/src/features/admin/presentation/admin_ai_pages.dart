import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_model_editors.dart';
import 'admin_page_content.dart';
import 'admin_table.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';

Widget buildModelsPage(AdminPageContentState state) {
    final response = asJsonMap(state.widget.results['llm.llm_providers_list']).isNotEmpty
        ? asJsonMap(state.widget.results['llm.llm_providers_list'])
        : asJsonMap(state.widget.results['llm.llm_models']);
    final providers = asJsonMaps(response['providers']);
    final models = <Map<String, dynamic>>[];
    for (final provider in providers) {
      for (final raw in asJsonMaps(provider['models'])) {
        models.add({...raw, '_provider': provider});
      }
    }
    final q = state.search.text.trim().toLowerCase();
    final shown = models.where((m) {
      final provider = asJsonMap(m['_provider']);
      final matches = switch (state.filter) {
        'all' => true,
        'unpriced' => m['unpriced'] == true,
        'disabled' => m['disabled'] == true,
        _ =>
          '${provider['id']}' == state.filter ||
              modelPurpose(m).toLowerCase() == state.filter,
      };
      return matches &&
          (q.isEmpty ||
              '${provider['name']} ${m['id']} ${m['name']}'
                  .toLowerCase()
                  .contains(q));
    }).toList();
    final palette = adminPalette(state.context);
    final purposeColor = {
      for (var i = 0; i < modelKinds.length; i++)
        modelKinds[i].$2: palette[i % palette.length],
    };
    final present = [
      for (final k in modelKinds)
        if (models.any((m) => modelPurpose(m) == k.$2)) k.$2,
    ];
    final unpriced = models.where((m) => m['unpriced'] == true).length;
    final disabled = models.where((m) => m['disabled'] == true).length;
    final vercel = providers.where((p) => '${p['kind']}' == 'vercel').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminGrid(
          maxColumns: 2,
          minTileWidth: 340,
          children: [
            AdminSectionCard(
              title: state.context.l10n.modelsByPurpose,
              icon: AppIcons.shapes,
              child: AdminDonutPanel(
                size: 132,
                center: '${models.length}',
                caption: 'models',
                slices: [
                  for (final purpose in present)
                    AdminChartSlice(
                      purpose,
                      models
                          .where((m) => modelPurpose(m) == purpose)
                          .length
                          .toDouble(),
                      purposeColor[purpose]!,
                    ),
                ],
              ),
            ),
            AdminSectionCard(
              title: state.context.l10n.outputPricePer1mTokens,
              icon: AppIcons.chartColumn,
              child: AdminBarList(
                maxItems: 5,
                empty: state.context.l10n.noPricedModelsYet,
                items: [
                  for (final m in models)
                    AdminChartSlice(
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
        SizedBox(height: state.context.space(18)),
        state.toolbar(
          AdminSearchField(
            controller: state.search,
            hint: state.context.l10n.searchProviderOrModel,
            onChanged: (_) => state.update(() {}),
          ),
          [
            if (vercel.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => state.importVercel(vercel),
                icon: Icon(AppIcons.download, size: state.context.iconSize(18)),
                label: AdminText(state.context.l10n.importFromVercel),
              ),
            FilledButton.icon(
              onPressed: providers.isEmpty ? null : () => state.showModel(providers),
              icon: Icon(AppIcons.plus, size: state.context.iconSize(18)),
              label: AdminText(state.context.l10n.addModel),
            ),
          ],
        ),
        SizedBox(height: state.context.space(12)),
        AdminFilterChips<String>(
          selected: state.filter,
          onSelected: (v) => state.update(() => state.filter = v),
          options: [
            AdminFilterOption('all', state.context.l10n.all, count: models.length),
            for (final purpose in present)
              AdminFilterOption(
                purpose.toLowerCase(),
                purpose,
                count: models.where((m) => modelPurpose(m) == purpose).length,
              ),
            if (unpriced > 0)
              AdminFilterOption('unpriced', state.context.l10n.needsAPrice, count: unpriced),
            if (disabled > 0)
              AdminFilterOption('disabled', state.context.l10n.disabled, count: disabled),
            for (final p in providers)
              AdminFilterOption(
                '${p['id']}',
                '${p['name']}',
                icon: AppIcons.hub,
              ),
          ],
        ),
        SizedBox(height: state.context.space(14)),
        AdminDataTable(
          empty: providers.isEmpty
              ? state.context.l10n.addAProviderFirstThenAdd
              : state.context.l10n.noModelsMatch,
          columns: [
            AdminTableColumn(state.context.l10n.provider, width: 180),
            AdminTableColumn(state.context.l10n.model, width: 260),
            AdminTableColumn(state.context.l10n.purpose, width: 130),
            AdminTableColumn(state.context.l10n.price, width: 260, align: TextAlign.end),
            AdminTableColumn(state.context.l10n.actions, width: 170, align: TextAlign.end),
          ],
          rows: [
            for (final m in shown)
              [
                Row(
                  children: [
                    Icon(
                      asJsonMap(m['_provider'])['enabled'] == false
                          ? AppIcons.cloudOff
                          : AppIcons.cloudCheck,
                      size: state.context.iconSize(18),
                      color: asJsonMap(m['_provider'])['enabled'] == false
                          ? Theme.of(state.context).colorScheme.onSurfaceVariant
                          : AppColors.successOf(state.context),
                    ),
                    SizedBox(width: state.context.space(8)),
                    Expanded(
                      child: primaryCell(
                        '${asJsonMap(m['_provider'])['name']}',
                        asJsonMap(m['_provider'])['enabled'] == false
                            ? 'disabled'
                            : 'enabled',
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
                AdminPageContentTag(modelPurpose(m), color: purposeColor[modelPurpose(m)]),
                AdminText(
                  modelPriceText(m),
                  textAlign: TextAlign.end,
                  style: m['unpriced'] == true
                      ? TextStyle(
                          color: AppColors.warningOf(state.context),
                          fontWeight: state.context.weight(700),
                        )
                      : null,
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    IconButton(
                      tooltip: m['disabled'] == true
                          ? state.context.l10n.enableModel
                          : state.context.l10n.disableModel,
                      onPressed: () =>
                          state.setModelDisabled(m, m['disabled'] != true),
                      icon: Icon(
                        m['disabled'] == true
                            ? AppIcons.eyeOff
                            : AppIcons.eye,
                        size: state.context.iconSize(18),
                      ),
                    ),
                    IconButton(
                      tooltip: state.context.l10n.editModel,
                      onPressed: () => state.showModel(
                        providers,
                        provider: asJsonMap(m['_provider']),
                        model: m,
                      ),
                      icon: Icon(AppIcons.pencil, size: state.context.iconSize(18)),
                    ),
                    IconButton(
                      tooltip: state.context.l10n.removeModel,
                      onPressed: () => state.removeModel(m),
                      icon: Icon(AppIcons.trash2, size: state.context.iconSize(18)),
                    ),
                  ],
                ),
              ],
          ],
        ),
      ],
    );
  }

Future<void> buildSetModelDisabled(AdminPageContentState state, Map<String, dynamic> model, bool disabled) {
    final provider = asJsonMap(model['_provider']);
    return state.widget.onDirectAction('llm', 'llm_provider_set', {
      ...provider,
      'models': [
        for (final m in asJsonMaps(provider['models']))
          if ('${m['id']}' == '${model['id']}')
            ({...m}..remove('disabled'))
              ..addAll({if (disabled) 'disabled': true})
          else
            m,
      ],
    });
  }

Future<void> buildImportVercel(AdminPageContentState state, List<Map<String, dynamic>> vercel) async {
    final last = [
      for (final p in vercel)
        for (final m in asJsonMaps(p['models']))
          if (m['markup'] is num) asJsonNum(m['markup']),
    ];
    final picked = await showAppDialog<(String, double)>(
      context: state.context,
      builder: (_) => ImportVercelDialog(
        providers: vercel,
        markup: last.isEmpty ? null : last.first.toDouble(),
      ),
    );
    if (picked == null || !state.mounted) return;
    dynamic result;
    try {
      result = await state.widget.onDirectAction('llm', 'llm_import_vercel', {
        'provider_id': picked.$1,
        'markup': picked.$2,
      });
    } catch (_) {
      return; // The console reports the error.
    }
    await state.widget.onRefresh();
    if (!state.mounted) return;
    final r = asJsonMap(result);
    final skipped = asJsonMap(r['skipped']);
    final needPrice = stringList(r['need_price']);
    final gone = stringList(r['gone']);
    await showAppDialog<void>(
      context: state.context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.fileCheck),
        title: AdminText(context.l10n.vercelModelsImported),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminText(
                context.l10n.addedUpdatedUnchangedAtVercelS(integer(r['added']), integer(r['updated']), integer(r['unchanged']), compactDecimal(asJsonNum(r['markup']))),
              ),
              if (skipped.isNotEmpty) ...[
                SizedBox(height: context.space(8)),
                AdminText(
                  state.context.l10n.skippedList(skipped.entries.map((e) => '${e.value} ${e.key}').join(', ')),
                  style: state.muted(),
                ),
              ],
              if (needPrice.isNotEmpty) ...[
                SizedBox(height: context.space(8)),
                AdminText(
                  context.l10n.needAPriceBeforeTheyAre(needPrice.length, needPrice.take(8).join(', '), needPrice.length > 8 ? '…' : ''),
                  style: TextStyle(color: AppColors.warningOf(context)),
                ),
              ],
              if (gone.isNotEmpty) ...[
                SizedBox(height: context.space(8)),
                AdminText(
                  context.l10n.importedBeforeAreNoLongerListed(gone.length, gone.take(8).join(', '), gone.length > 8 ? '…' : ''),
                  style: state.muted(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: AdminText(context.l10n.done),
          ),
        ],
      ),
    );
  }

Future<void> buildShowModel(
  AdminPageContentState state,
    List<Map<String, dynamic>> providers, {
    Map<String, dynamic>? provider,
    Map<String, dynamic>? model,
  }) async {
    final selected =
        provider ??
        providers.firstWhere(
          (p) => '${p['id']}' == state.filter,
          orElse: () => providers.first,
        );
    await showAppDialog<void>(
      context: state.context,
      builder: (_) => ModelEditorDialog(
        providers: providers,
        provider: selected,
        model: model,
        onSave: (nextProvider) =>
            state.widget.onDirectAction('llm', 'llm_provider_set', nextProvider),
      ),
    );
  }

Future<void> buildRemoveModel(AdminPageContentState state, Map<String, dynamic> model) async {
    final provider = asJsonMap(model['_provider']);
    final confirmed = await showAppDialog<bool>(
      context: state.context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.trash2),
        title: AdminText(context.l10n.remove2("${model['name'] ?? model['id']}")),
        content: AdminText(
          context.l10n.agentsUsingItWillFallBack("${provider['name']}"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: AdminText(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: AdminText(context.l10n.remove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.widget.onDirectAction('llm', 'llm_provider_set', {
      ...provider,
      'models': asJsonMaps(
        provider['models'],
      ).where((item) => '${item['id']}' != '${model['id']}').toList(),
    });
  }

Widget buildDecisionPage(AdminPageContentState state) {
    final setting = asJsonMap(state.widget.results['llm.llm_decision_get']);
    final providers = asJsonMaps(setting['providers']);
    final enabled = setting['enabled'] == true;
    final providerId = '${setting['provider_id'] ?? ''}';
    final modelId = '${setting['model_id'] ?? ''}';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          state.settingStatus(setting),
          SizedBox(height: state.context.space(16)),
          AdminSectionCard(
            title: state.context.l10n.fastDecisionModel,
            icon: AppIcons.zap,
            subtitle: state.context.l10n.appSelectionRoutingProgressAndCompletion,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSwitchCard(
                  icon: AppIcons.split,
                  title: enabled ? state.context.l10n.onLabel : state.context.l10n.off,
                  subtitle: enabled
                      ? state.context.l10n.decisionsUseTheFastModelBelow
                      : modelId.isEmpty
                      ? state.context.l10n.pickAProviderAndModelBelow
                      : state.context.l10n.everyAgentDecidesWithItsOwn,
                  value: enabled,
                  onChanged: modelId.isEmpty && !enabled
                      ? null
                      : (value) => state.widget.onDirectAction(
                          'llm',
                          'llm_decision_set',
                          state.decisionBody(setting, enabled: value),
                        ),
                ),
                SizedBox(height: state.context.space(20)),
                state.modelPicker(
                  slot: 'decision',
                  providers: providers,
                  providerId: providerId,
                  modelId: modelId,
                  modelsOf: (id) => state.decisionModels(providers, id),
                  onSelect: (provider, model) => state.widget.onDirectAction(
                    'llm',
                    'llm_decision_set',
                    state.decisionBody(setting, provider: provider, model: model),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

Widget buildImageModelPage(AdminPageContentState state) {
    final setting = asJsonMap(state.widget.results['llm.llm_image_get']);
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
      providers.cast<Map<String, dynamic>?>().firstWhere(
        (p) => '${p?['id']}' == id,
        orElse: () => null,
      )?['image_models'],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          state.settingStatus(setting),
          SizedBox(height: state.context.space(16)),
          AdminSectionCard(
            title: state.context.l10n.imageModel,
            icon: AppIcons.image,
            subtitle:
                state.context.l10n.agentsMakeImagesThroughThePlatform,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSwitchCard(
                  icon: AppIcons.image,
                  title: enabled ? state.context.l10n.onLabel : state.context.l10n.off,
                  subtitle: enabled
                      ? state.context.l10n.imagesAreMadeWithTheModel
                      : modelId.isEmpty
                      ? state.context.l10n.pickAProviderAndModelBelow2
                      : state.context.l10n.agentsCannotMakeImages,
                  value: enabled,
                  onChanged: modelId.isEmpty && !enabled
                      ? null
                      : (value) => state.widget.onDirectAction(
                          'llm',
                          'llm_image_set',
                          body(on: value),
                        ),
                ),
                SizedBox(height: state.context.space(20)),
                state.modelPicker(
                  slot: 'image',
                  providers: providers,
                  providerId: providerId,
                  modelId: modelId,
                  modelsOf: imageModels,
                  onSelect: (provider, model) => state.widget.onDirectAction(
                    'llm',
                    'llm_image_set',
                    body(provider: provider, model: model),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

Widget buildVoicePage(AdminPageContentState state) {
    final setting = asJsonMap(state.widget.results['llm.llm_voice_get']);
    final roles = asJsonMap(setting['roles']);
    final providers = asJsonMaps(setting['providers']);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminSectionCard(
            title: state.context.l10n.liveVoice,
            icon: AppIcons.speech,
            subtitle:
                state.context.l10n.powersTalkOnTheHomeDecillion,
            child: AdminText(
              providers.isEmpty
                  ? state.context.l10n.noEnabledLlmProviderWithAn
                  : state.context.l10n.eachRoleNeedsAModelMarked,
              style: Theme.of(state.context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(state.context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          SizedBox(height: state.context.space(16)),
          state.voiceRoleCard(
            role: 'transcription',
            title: state.context.l10n.transcriptionStt,
            icon: AppIcons.mic,
            subtitle:
                state.context.l10n.turnsThePersonSSpokenAudio,
            roles: roles,
            providers: providers,
            showVoiceName: false,
          ),
          SizedBox(height: state.context.space(16)),
          state.voiceRoleCard(
            role: 'speech',
            title: state.context.l10n.speechTts,
            icon: AppIcons.volume2,
            subtitle:
                state.context.l10n.speaksBuddySReplyAloudMark,
            roles: roles,
            providers: providers,
            showVoiceName: true,
          ),
          SizedBox(height: state.context.space(16)),
          state.voiceRoleCard(
            role: 'live',
            title: state.context.l10n.liveRealtime,
            icon: AppIcons.waves,
            subtitle:
                state.context.l10n.optionalEndToEndRealtimeModel,
            roles: roles,
            providers: providers,
            showVoiceName: true,
          ),
        ],
      ),
    );
  }

Widget buildVoiceRoleCard(AdminPageContentState state, {
    required String role,
    required String title,
    required IconData icon,
    required String subtitle,
    required Map<String, dynamic> roles,
    required List<Map<String, dynamic>> providers,
    required bool showVoiceName,
  }) {
    final r = asJsonMap(roles[role]);
    final enabled = r['enabled'] == true;
    final active = r['active'] == true;
    final providerId = '${r['provider_id'] ?? ''}';
    final modelId = '${r['model_id'] ?? ''}';
    final voice = '${r['voice'] ?? ''}';
    final status = '${r['status'] ?? ''}';
    Map<String, dynamic> body({
      bool? on,
      String? provider,
      String? model,
      String? voiceName,
    }) =>
        {
          'role': role,
          'enabled': on ?? enabled,
          'provider_id': provider ?? providerId,
          'model_id': model ?? modelId,
          'voice': voiceName ?? voice,
        };
    List<Map<String, dynamic>> roleModels(String id) {
      final p = providers.cast<Map<String, dynamic>?>().firstWhere(
            (x) => '${x?['id']}' == id,
            orElse: () => null,
          );
      final byRole = asJsonMap(p?['models']);
      return asJsonMaps(byRole[role]);
    }

    return AdminSectionCard(
      title: title,
      icon: icon,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (status.isNotEmpty) ...[
            AdminText(
              status,
              style: Theme.of(state.context).textTheme.bodySmall?.copyWith(
                    color: active
                        ? Theme.of(state.context).colorScheme.primary
                        : Theme.of(state.context).colorScheme.onSurfaceVariant,
                  ),
            ),
            SizedBox(height: state.context.space(12)),
          ],
          AppSwitchCard(
            icon: icon,
            title: enabled ? (active ? 'On' : 'On, but unusable') : state.context.l10n.off,
            subtitle: enabled
                ? (active
                    ? 'This role uses the model below.'
                    : 'Enabled, but the model is missing or misconfigured — check Providers and Models.')
                : modelId.isEmpty
                    ? state.context.l10n.pickAProviderAndModelBelow3
                    : state.context.l10n.roleIsOffTalkWillNot,
            value: enabled,
            onChanged: modelId.isEmpty && !enabled
                ? null
                : (value) => state.widget.onDirectAction(
                      'llm',
                      'llm_voice_set',
                      body(on: value),
                    ),
          ),
          SizedBox(height: state.context.space(20)),
          state.modelPicker(
            slot: 'voice-$role',
            providers: providers,
            providerId: providerId,
            modelId: modelId,
            modelsOf: roleModels,
            onSelect: (provider, model) => state.widget.onDirectAction(
              'llm',
              'llm_voice_set',
              body(on: true, provider: provider, model: model),
            ),
          ),
          if (showVoiceName) ...[
            SizedBox(height: state.context.space(18)),
            TextFormField(
              key: ValueKey('voice-name-$role-$voice'),
              initialValue: voice,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: state.context.l10n.voiceNameOptional,
                hintText: state.context.l10n.afHeartAlloyPuck,
                border: const OutlineInputBorder(),
                helperText: state.context.l10n.pressEnterToSaveLeaveBlank,
              ),
              onFieldSubmitted: (value) => state.widget.onDirectAction(
                'llm',
                'llm_voice_set',
                body(voiceName: value.trim()),
              ),
            ),
          ],
        ],
      ),
    );
  }

Widget buildModelPicker(AdminPageContentState state, {
    required String slot,
    required List<Map<String, dynamic>> providers,
    required String providerId,
    required String modelId,
    required List<Map<String, dynamic>> Function(String providerId) modelsOf,
    required void Function(String providerId, String modelId) onSelect,
    bool allowNone = false,
  }) {
    final picked = state.pickedProvider[slot];
    final shownProvider = picked ?? providerId;
    final models = modelsOf(shownProvider);
    final shownModel = picked != null ? '' : modelId;
    List<AppChoice<String>> choices(
      List<Map<String, dynamic>> options,
      String value,
      IconData icon,
    ) => [
      for (final o in options)
        AppChoice('${o['id']}', '${o['name'] ?? o['id']}', icon: icon),
      if (value.isNotEmpty && !options.any((o) => '${o['id']}' == value))
        AppChoice(
          value,
          '$value (unavailable)',
          icon: AppIcons.warning,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppChoiceField<String>(
          label: state.context.l10n.provider,
          value: shownProvider,
          onChanged: (v) {
            if (v == shownProvider) return;
            final offered = modelsOf(v);
            if (v.isEmpty || offered.isNotEmpty) {
              state.update(() => state.pickedProvider.remove(slot));
              onSelect(v, v.isEmpty ? '' : '${offered.first['id']}');
            } else {
              state.update(() => state.pickedProvider[slot] = v);
            }
          },
          choices: [
            if (allowNone)
              AppChoice(
                '',
                state.context.l10n.noneNotUsed,
                icon: AppIcons.circleMinus,
              ),
            ...choices(providers, shownProvider, AppIcons.hub),
          ],
        ),
        if (shownProvider.isNotEmpty) ...[
          SizedBox(height: state.context.space(18)),
          AppChoiceField<String>(
            label: state.context.l10n.model,
            hint: models.isEmpty
                ? state.context.l10n.thisProviderOffersNoModelFor
                : null,
            value: shownModel,
            onChanged: (v) {
              if (v == shownModel) return;
              state.update(() => state.pickedProvider.remove(slot));
              onSelect(shownProvider, v);
            },
            choices: choices(models, shownModel, AppIcons.brain),
          ),
        ],
      ],
    );
  }

Widget buildMemoryModelsPage(AdminPageContentState state) {
    final setting = asJsonMap(state.widget.results['llm.llm_memory_get']);
    final providers = asJsonMaps(setting['providers']);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          state.settingStatus(setting),
          SizedBox(height: state.context.space(16)),
          state.memorySlot(
            title: state.context.l10n.memoryChatModel,
            icon: AppIcons.notebookPen,
            hint:
                state.context.l10n.readsEachFinishedConversationAndWrites,
            providers: providers,
            setting: setting,
            providerKey: 'chat_provider_id',
            modelKey: 'chat_model_id',
            listKey: 'chat_models',
            active: setting['chat_active'],
          ),
          SizedBox(height: state.context.space(16)),
          state.memorySlot(
            title: state.context.l10n.embeddingModel,
            icon: AppIcons.chartScatter,
            hint:
                state.context.l10n.turnsMemoriesIntoVectorsSoAgents,
            providers: providers,
            setting: setting,
            providerKey: 'embedding_provider_id',
            modelKey: 'embedding_model_id',
            listKey: 'embedding_models',
            active: setting['embedding_active'],
            confirm: true,
          ),
          SizedBox(height: state.context.space(14)),
          AdminText(
            state.context.l10n.projectsPayForMemoryTokenUse,
            style: state.muted(),
          ),
        ],
      ),
    );
  }

Widget buildMemorySlot(AdminPageContentState state, {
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
      final provider = providers.cast<Map<String, dynamic>?>().firstWhere(
        (p) => '${p?['id']}' == id,
        orElse: () => null,
      );
      return asJsonMaps(provider?[listKey] ?? provider?['models']);
    }

    Future<void> save(Map<String, dynamic> body) async {
      if (confirm &&
          !await state.showConfirm(
            state.context.l10n.reIndexEveryProject,
            state.context.l10n.changingTheEmbeddingModelRebuildsEvery,
            state.context.l10n.changeModel,
          )) {
        return;
      }
      await state.widget.onDirectAction('llm', 'llm_memory_set', body);
    }

    return AdminSectionCard(
      title: title,
      icon: icon,
      subtitle: hint,
      trailing: active == null
          ? null
          : AdminStatusPill(active == true ? 'active' : 'off'),
      child: state.modelPicker(
        slot: providerKey,
        allowNone: true,
        providers: providers,
        providerId: providerId,
        modelId: '${setting[modelKey] ?? ''}',
        modelsOf: modelsOf,
        onSelect: (provider, model) => save({
          ...state.memoryBody(setting),
          providerKey: provider,
          modelKey: model,
        }),
      ),
    );
  }

Widget buildSettingStatus(AdminPageContentState state, Map<String, dynamic> setting) {
    final scheme = Theme.of(state.context).colorScheme;
    final active = setting['active'] == true;
    final partly =
        !active &&
        (setting['chat_active'] == true || setting['embedding_active'] == true);
    final color = active
        ? AppColors.successOf(state.context)
        : partly
        ? AppColors.warningOf(state.context)
        : scheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: state.context.insets(const EdgeInsets.all(18)),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: .12),
        shape: state.context.style.shape(AppShape.innerOf(state.context)),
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
            size: state.context.iconSize(28),
          ),
          SizedBox(width: state.context.space(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminText(
                  active
                      ? state.context.l10n.inEffect
                      : partly
                      ? state.context.l10n.partlyInEffect
                      : state.context.l10n.notInEffect,
                  style: TextStyle(
                    fontSize: state.context.text.lead,
                    fontWeight: state.context.weight(700),
                  ),
                ),
                SizedBox(height: state.context.space(2)),
                AdminText(
                  '${setting['status'] ?? 'No status from the node.'}',
                  style: state.muted(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

Map<String, dynamic> buildDecisionBody(
  AdminPageContentState state,
    Map<String, dynamic> setting, {
    bool? enabled,
    String? provider,
    String? model,
  }) => {
    'enabled': enabled ?? setting['enabled'] == true,
    'provider_id': provider ?? setting['provider_id'] ?? '',
    'model_id': model ?? setting['model_id'] ?? '',
  };

Map<String, dynamic> buildMemoryBody(AdminPageContentState state, Map<String, dynamic> setting) => {
    'chat_provider_id': setting['chat_provider_id'] ?? '',
    'chat_model_id': setting['chat_model_id'] ?? '',
    'embedding_provider_id': setting['embedding_provider_id'] ?? '',
    'embedding_model_id': setting['embedding_model_id'] ?? '',
  };

List<Map<String, dynamic>> buildDecisionModels(
  AdminPageContentState state,
    List<Map<String, dynamic>> providers,
    String providerId,
  ) {
    final provider = providers.cast<Map<String, dynamic>?>().firstWhere(
      (p) => '${p?['id']}' == providerId,
      orElse: () => null,
    );
    return asJsonMaps(provider?['decision_models'] ?? provider?['models']);
  }
