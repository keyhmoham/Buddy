import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/llm_provider.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/admin_reads.dart';

/// Admin panel section managing the node's LLM providers: API keys (owned by
/// the admin's account), the models agents can choose as their backbone and the
/// input/output token prices users are charged (credits per 1M tokens). LLM
/// usage charges are paid to the admin wallet that owns the keys.
class LlmProvidersTab extends ConsumerStatefulWidget {
  const LlmProvidersTab({super.key});
  @override
  ConsumerState<LlmProvidersTab> createState() => _LlmProvidersTabState();
}

class _LlmProvidersTabState extends ConsumerState<LlmProvidersTab> {
  /// Reads the list again; it stays on screen when that fails.
  Future<void> _refresh() async {
    ref.invalidate(llmProvidersProvider);
    try {
      await ref.read(llmProvidersProvider.future);
    } catch (e) {
      tell(appL10n.couldNotRefresh(e));
    }
  }

  Future<void> _edit([LlmProvider? provider]) async {
    final kinds = ref.read(llmProvidersProvider).value?.kinds ?? const <LlmKind>[];
    final saved = await showAppForm<bool>(context, _ProviderForm(kinds: kinds, provider: provider));
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _delete(LlmProvider p) async {
    final ok = await askFirst(
      context,
      title: context.l10n.delete(p.name),
      text: context.l10n.agentsUsingThisProviderFallBack,
      action: context.l10n.delete2,
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).adminDeleteLlmProvider(p.id);
      await _refresh();
    } catch (e) {
      tell(appL10n.deleteFailed(e));
    }
  }

  Future<void> _quick(LlmProvider p, {bool? enabled, bool? isDefault}) async {
    try {
      await ref
          .read(buddyServiceProvider)
          .adminSetLlmProvider(
            id: p.id,
            name: p.name,
            kind: p.kind,
            baseUrl: p.baseUrl,
            enabled: enabled ?? p.enabled,
            isDefault: isDefault ?? p.isDefault,
            models: p.models,
            imageModel: p.imageModel,
            imagePrice: p.imagePrice,
          );
      await _refresh();
    } catch (error) {
      tell(appL10n.couldNotUpdateProvider(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final read = ref.watch(llmProvidersProvider);
    if (read.isLoading && !read.hasValue) return const SkeletonList();
    if (!read.hasValue) {
      return Center(child: ConsoleEmpty(context.l10n.couldNotLoadProviders, '${read.error}', icon: AppIcons.cloudOff));
    }
    final providers = read.requireValue.providers;
    final enabled = providers.where((p) => p.enabled).length;
    final missing = providers.where((p) => !p.hasKey).length;
    final models = providers.fold<int>(0, (sum, p) => sum + p.models.length);
    return ListView(
      padding: context.insets(const EdgeInsets.only(top: 8, bottom: 48)),
      children: [
        ConsoleGrid(
          children: [
            ConsoleFigure(
              label: context.l10n.providers,
              value: '${providers.length}',
              icon: AppIcons.hub,
              hint: '$enabled enabled',
              progress: providers.isEmpty ? 0 : enabled / providers.length,
            ),
            ConsoleFigure(
              label: context.l10n.models,
              value: '$models',
              icon: AppIcons.brain,
              tone: AppColors.cyanOf(context),
              hint: context.l10n.pricesAreSetUnderModels,
            ),
            ConsoleFigure(
              label: context.l10n.missingKeys,
              value: '$missing',
              icon: AppIcons.keyRound,
              tone: missing > 0 ? AppColors.dangerOf(context) : AppColors.successOf(context),
              hint: missing > 0 ? context.l10n.agentsCannotUseThese : context.l10n.everyKeyIsSet,
            ),
          ],
        ),
        SizedBox(height: context.space(18)),
        LayoutBuilder(
          builder: (context, constraints) {
            final text = ConsoleText(
              context.l10n.agentsRunOnTheseProvidersToken,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            );
            final add = FilledButton.icon(
              onPressed: () => _edit(),
              icon: Icon(AppIcons.plus, size: context.iconSize(18)),
              label: ConsoleText(context.l10n.addProvider),
            );
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  SizedBox(height: context.space(10)),
                  add,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: text),
                SizedBox(width: context.space(12)),
                add,
              ],
            );
          },
        ),
        SizedBox(height: context.space(14)),
        if (providers.isEmpty)
          ConsoleEmpty(context.l10n.noProvidersYet, context.l10n.agentsNeedAnEnabledProviderWith, icon: AppIcons.hub)
        else
          ConsoleGrid(maxColumns: 2, minTileWidth: 360, children: [for (final p in providers) _card(p)]),
      ],
    );
  }

  Widget _card(LlmProvider p) {
    final scheme = Theme.of(context).colorScheme;
    return GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 18, 12, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppAvatar(p.name, size: 44, icon: AppIcons.hub),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConsoleText(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                      ),
                      ConsoleText(
                        p.kind,
                        style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (p.isDefault) AppTag(context.l10n.defaultLabel, color: AppColors.primaryOf(context)),
                PackSwitch(
                  value: p.enabled,
                  onChanged: (v) => _quick(p, enabled: v),
                ),
              ],
            ),
            SizedBox(height: context.space(14)),
            ConsoleFact(context.l10n.endpoint, p.baseUrl.isEmpty ? 'Default for the kind' : p.baseUrl),
            Row(
              children: [
                Expanded(
                  child: ConsoleText(
                    context.l10n.apiKey,
                    style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                  ),
                ),
                ConsoleStatus(p.hasKey ? 'ok' : 'error'),
                SizedBox(width: context.space(8)),
                ConsoleText(
                  p.hasKey ? (p.keyPreview.isEmpty ? 'Set' : p.keyPreview) : context.l10n.missing,
                  style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: context.weight(700),
                    color: p.hasKey ? scheme.onSurface : AppColors.dangerOf(context),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.space(4)),
            ConsoleFact(context.l10n.models, '${p.models.length}'),
            SizedBox(height: context.space(4)),
            Row(
              children: [
                if (!p.isDefault)
                  TextButton.icon(
                    onPressed: p.enabled ? () => _quick(p, isDefault: true) : null,
                    icon: Icon(AppIcons.star, size: context.iconSize(18)),
                    label: ConsoleText(context.l10n.makeDefault),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: context.l10n.edit,
                  onPressed: () => _edit(p),
                  icon: Icon(AppIcons.pencil, size: context.iconSize(20)),
                ),
                IconButton(
                  tooltip: context.l10n.delete2,
                  onPressed: () => _delete(p),
                  icon: Icon(AppIcons.trash2, size: context.iconSize(20)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One editable model row of the provider form.
class _ModelRow {
  _ModelRow([this.original])
    : id = TextEditingController(text: original?.id ?? ''),
      name = original?.name ?? '',
      capabilities = original?.capabilities ?? const [],
      input = TextEditingController(text: original == null ? '' : formatCredits(original.inputPrice)),
      output = TextEditingController(text: original == null ? '' : formatCredits(original.outputPrice));

  /// The model as the node had it (null for a new row).
  final LlmModel? original;
  final TextEditingController id;
  final String name;
  final List<String> capabilities;
  final TextEditingController input;
  final TextEditingController output;

  void dispose() {
    id.dispose();
    input.dispose();
    output.dispose();
  }
}

class _ProviderForm extends ConsumerStatefulWidget {
  const _ProviderForm({required this.kinds, this.provider});
  final List<LlmKind> kinds;
  final LlmProvider? provider;
  @override
  ConsumerState<_ProviderForm> createState() => _ProviderFormState();
}

class _ProviderFormState extends ConsumerState<_ProviderForm> {
  late String kind;
  late final TextEditingController name;
  late final TextEditingController baseUrl;
  final apiKey = TextEditingController();
  late final TextEditingController imageModel;
  late final TextEditingController imagePrice;
  late bool enabled;
  late bool isDefault;
  late final List<_ModelRow> rows;
  bool saving = false;
  String _problem = '';

  bool get editing => widget.provider != null;

  @override
  void initState() {
    super.initState();
    final p = widget.provider;
    kind = p?.kind ?? (widget.kinds.isNotEmpty ? widget.kinds.first.kind : 'openai');
    name = TextEditingController(text: p?.name ?? _kindName(kind));
    baseUrl = TextEditingController(text: p?.baseUrl ?? _kindUrl(kind));
    imageModel = TextEditingController(text: p?.imageModel ?? '');
    imagePrice = TextEditingController(text: p == null ? '' : formatCredits(p.imagePrice));
    enabled = p?.enabled ?? true;
    isDefault = p?.isDefault ?? false;
    rows = [for (final m in p?.models ?? const <LlmModel>[]) _ModelRow(m)];
    if (rows.isEmpty) rows.add(_ModelRow());
  }

  @override
  void dispose() {
    name.dispose();
    baseUrl.dispose();
    apiKey.dispose();
    imageModel.dispose();
    imagePrice.dispose();
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _kindName(String k) => widget.kinds.where((x) => x.kind == k).map((x) => x.name).firstOrNull ?? k;
  String _kindUrl(String k) => widget.kinds.where((x) => x.kind == k).map((x) => x.baseUrl).firstOrNull ?? '';

  void _selectKind(String k) {
    setState(() {
      // Replace the name/URL only while they still hold the previous preset.
      if (name.text.trim().isEmpty || name.text == _kindName(kind)) {
        name.text = _kindName(k);
      }
      if (baseUrl.text.trim().isEmpty || baseUrl.text == _kindUrl(kind)) {
        baseUrl.text = _kindUrl(k);
      }
      kind = k;
    });
  }

  Future<void> _save() async {
    final models = <LlmModel>[];
    for (final r in rows) {
      final id = r.id.text.trim();
      if (id.isEmpty) continue;
      final input = (double.tryParse(r.input.text.trim()) ?? 0) * 10000;
      final output = (double.tryParse(r.output.text.trim()) ?? 0) * 10000;
      // What the node stores beyond these fields stays; a price typed here is
      // no longer an import's price plus its markup.
      final extra = {...?r.original?.extra};
      final repriced = r.original != null && (input != r.original!.inputPrice || output != r.original!.outputPrice);
      if (repriced) {
        extra
          ..remove('markup')
          ..remove('base_input_price')
          ..remove('base_output_price');
        if (input > 0 || output > 0) extra.remove('unpriced');
      }
      models.add(
        LlmModel(
          id: id,
          name: r.name,
          inputPrice: input,
          outputPrice: output,
          capabilities: r.capabilities,
          extra: extra,
        ),
      );
    }
    String? problem;
    if (models.isEmpty) problem = context.l10n.addAtLeastOneModel;
    if (!editing && apiKey.text.trim().isEmpty) problem = context.l10n.apiKeyRequired;
    setState(() {
      _problem = problem ?? '';
      saving = problem == null;
    });
    if (problem != null) return;
    try {
      await ref
          .read(buddyServiceProvider)
          .adminSetLlmProvider(
            id: widget.provider?.id,
            name: name.text.trim(),
            kind: kind,
            baseUrl: baseUrl.text.trim(),
            apiKey: apiKey.text.trim(),
            enabled: enabled,
            isDefault: isDefault,
            models: models,
            imageModel: imageModel.text.trim(),
            imagePrice: (double.tryParse(imagePrice.text.trim()) ?? 0) * 10000,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        _problem = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: editing ? context.l10n.editLlmProvider : context.l10n.addLlmProvider,
    submit: context.l10n.save,
    busy: saving,
    error: _problem,
    onSubmit: _save,
    children: [
      ListCard(
        children: [
          SettingsChoiceRow<String>(
            icon: AppIcons.hub,
            label: context.l10n.provider,
            value: kind,
            onChanged: _selectKind,
            choices: [
              for (final k in widget.kinds) AppChoice(k.kind, k.name),
              if (widget.kinds.every((k) => k.kind != kind)) AppChoice(kind, kind),
            ],
          ),
          QuietSwitchTile(
            icon: AppIcons.power,
            label: context.l10n.enabled,
            subtitle: context.l10n.agentsCanRunOnThisProvider,
            value: enabled,
            onChanged: (v) => setState(() => enabled = v),
          ),
          QuietSwitchTile(
            icon: AppIcons.star,
            label: context.l10n.defaultProvider,
            subtitle: context.l10n.usedByAgentsCreatedWithoutAn,
            value: isDefault,
            onChanged: (v) => setState(() => isDefault = v),
          ),
        ],
      ),
      AppTextField(controller: name, label: context.l10n.displayName),
      AppTextField(controller: baseUrl, label: context.l10n.baseUrlOpenaiCompatible, hint: 'https://…/v1', code: true),
      AppTextField(
        controller: apiKey,
        label: context.l10n.apiKey,
        obscure: true,
        hint: editing
            ? context.l10n.leaveEmptyToKeep(widget.provider!.keyPreview)
            : context.l10n.pasteTheProviderApiKey,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFieldLabel(context.l10n.modelsAndTokenPricesCreditsPer),
          for (final row in rows)
            Padding(
              key: ObjectKey(row),
              padding: context.insets(const EdgeInsets.only(bottom: 12)),
              child: _model(context, row),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => rows.add(_ModelRow())),
              icon: Icon(AppIcons.plus, size: context.iconSize(18)),
              label: Text(context.l10n.addModel),
            ),
          ),
        ],
      ),
      AppTextField(
        controller: imageModel,
        label: context.l10n.imageModelOptional,
        hint: context.l10n.eGGptImage1,
        code: true,
      ),
      _price(imagePrice, context.l10n.creditsImage),
    ],
  );

  /// A model on a card of its own: its id, its two prices, and a way out.
  Widget _model(BuildContext context, _ModelRow row) => GlassSurface(
    child: Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: row.id,
            label: context.l10n.modelId,
            hint: context.l10n.eGGpt54,
            code: true,
            end: rows.length == 1
                ? null
                : RoundAction(
                    icon: AppIcons.trash2,
                    iconSize: 20,
                    tooltip: context.l10n.removeModel,
                    onPressed: () => setState(() {
                      rows.remove(row);
                      WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
                    }),
                  ),
          ),
          SizedBox(height: context.space(12)),
          Row(
            children: [
              Expanded(child: _price(row.input, context.l10n.inputPrice)),
              SizedBox(width: context.space(12)),
              Expanded(child: _price(row.output, context.l10n.outputPrice)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _price(TextEditingController c, String label) => AppTextField(
    controller: c,
    label: label,
    hint: '0',
    keyboard: const TextInputType.numberWithOptions(decimal: true),
  );
}
