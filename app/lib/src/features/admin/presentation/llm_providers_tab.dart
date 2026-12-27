import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/status_tag.dart';
import '../../../domain/models/llm_provider.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/admin_reads.dart';
import 'admin_cards.dart';
import 'admin_widgets.dart';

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
    final saved = await showAppDialog<bool>(
      context: context,
      builder: (_) => _ProviderDialog(kinds: kinds, provider: provider),
    );
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _delete(LlmProvider p) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AdminText(context.l10n.delete(p.name)),
        content: AdminText(context.l10n.agentsUsingThisProviderFallBack),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: AdminText(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: AdminText(context.l10n.delete2)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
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
      return Center(
        child: AdminEmptyState(context.l10n.couldNotLoadProviders, '${read.error}', icon: AppIcons.cloudOff),
      );
    }
    final providers = read.requireValue.providers;
    final enabled = providers.where((p) => p.enabled).length;
    final missing = providers.where((p) => !p.hasKey).length;
    final models = providers.fold<int>(0, (sum, p) => sum + p.models.length);
    return ListView(
      padding: context.insets(const EdgeInsets.only(top: 8, bottom: 48)),
      children: [
        AdminGrid(
          children: [
            AdminStatCard(
              label: context.l10n.providers,
              value: '${providers.length}',
              icon: AppIcons.hub,
              hint: '$enabled enabled',
              progress: providers.isEmpty ? 0 : enabled / providers.length,
            ),
            AdminStatCard(
              label: context.l10n.models,
              value: '$models',
              icon: AppIcons.brain,
              tone: AppColors.cyanOf(context),
              hint: context.l10n.pricesAreSetUnderModels,
            ),
            AdminStatCard(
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
            final text = AdminText(
              context.l10n.agentsRunOnTheseProvidersToken,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            );
            final add = FilledButton.icon(
              onPressed: () => _edit(),
              icon: Icon(AppIcons.plus, size: context.iconSize(18)),
              label: AdminText(context.l10n.addProvider),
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
          AdminEmptyState(context.l10n.noProvidersYet, context.l10n.agentsNeedAnEnabledProviderWith, icon: AppIcons.hub)
        else
          AdminGrid(maxColumns: 2, minTileWidth: 360, children: [for (final p in providers) _card(p)]),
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
                      AdminText(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                      ),
                      AdminText(
                        p.kind,
                        style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (p.isDefault) StatusTag(context.l10n.defaultLabel, AppColors.primaryOf(context)),
                PackSwitch(
                  value: p.enabled,
                  onChanged: (v) => _quick(p, enabled: v),
                ),
              ],
            ),
            SizedBox(height: context.space(14)),
            AdminKeyValue(context.l10n.endpoint, p.baseUrl.isEmpty ? 'Default for the kind' : p.baseUrl),
            Row(
              children: [
                Expanded(
                  child: AdminText(
                    context.l10n.apiKey,
                    style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                  ),
                ),
                AdminStatusPill(p.hasKey ? 'ok' : 'error'),
                SizedBox(width: context.space(8)),
                AdminText(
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
            AdminKeyValue(context.l10n.models, '${p.models.length}'),
            SizedBox(height: context.space(4)),
            Row(
              children: [
                if (!p.isDefault)
                  TextButton.icon(
                    onPressed: p.enabled ? () => _quick(p, isDefault: true) : null,
                    icon: Icon(AppIcons.star, size: context.iconSize(18)),
                    label: AdminText(context.l10n.makeDefault),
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

class _ProviderDialog extends ConsumerStatefulWidget {
  const _ProviderDialog({required this.kinds, this.provider});
  final List<LlmKind> kinds;
  final LlmProvider? provider;
  @override
  ConsumerState<_ProviderDialog> createState() => _ProviderDialogState();
}

class _ProviderDialogState extends ConsumerState<_ProviderDialog> {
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
    if (problem != null) {
      tell(problem);
      return;
    }
    setState(() => saving = true);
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
      setState(() => saving = false);
      tell(appL10n.saveFailed(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 780),
        child: Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(24, 22, 20, 18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: ShapeDecoration(
                      color: ThemeRoles.wellFill(context),
                      shape: context.style.shapeOf(context.corners(16)),
                    ),
                    child: Icon(AppIcons.hub, color: ThemeRoles.selectedInk(context)),
                  ),
                  SizedBox(width: context.space(14)),
                  Expanded(
                    child: AdminText(
                      editing ? context.l10n.editLlmProvider : context.l10n.addLlmProvider,
                      style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(AppIcons.close)),
                ],
              ),
              SizedBox(height: context.space(12)),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppChoiceField<String>(
                        label: context.l10n.provider,
                        value: kind,
                        onChanged: _selectKind,
                        choices: [
                          for (final k in widget.kinds) AppChoice(k.kind, k.name, icon: AppIcons.hub),
                          if (widget.kinds.every((k) => k.kind != kind)) AppChoice(kind, kind, icon: AppIcons.hub),
                        ],
                      ),
                      SizedBox(height: context.space(18)),
                      _field(context.l10n.displayName, name),
                      SizedBox(height: context.space(10)),
                      _field(context.l10n.baseUrlOpenaiCompatible, baseUrl, hint: 'https://…/v1'),
                      SizedBox(height: context.space(10)),
                      _field(
                        context.l10n.apiKey,
                        apiKey,
                        obscure: true,
                        hint: editing
                            ? context.l10n.leaveEmptyToKeep(widget.provider!.keyPreview)
                            : context.l10n.pasteTheProviderApiKey,
                      ),
                      SizedBox(height: context.space(6)),
                      SizedBox(height: context.space(10)),
                      AppSwitchCard(
                        icon: AppIcons.power,
                        title: context.l10n.enabled,
                        subtitle: context.l10n.agentsCanRunOnThisProvider,
                        value: enabled,
                        onChanged: (v) => setState(() => enabled = v),
                      ),
                      SizedBox(height: context.space(10)),
                      AppSwitchCard(
                        icon: AppIcons.starFilled,
                        title: context.l10n.defaultProvider,
                        subtitle: context.l10n.usedByAgentsCreatedWithoutAn,
                        value: isDefault,
                        onChanged: (v) => setState(() => isDefault = v),
                      ),
                      SizedBox(height: context.space(18)),
                      _label(context.l10n.modelsAndTokenPricesCreditsPer),
                      for (var i = 0; i < rows.length; i++)
                        Padding(
                          padding: context.insets(const EdgeInsets.only(bottom: 8)),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final id = _field(context.l10n.modelId, rows[i].id, hint: context.l10n.eGGpt54);
                              final prices = [
                                Expanded(flex: 2, child: _field(context.l10n.inputPrice, rows[i].input, number: true)),
                                SizedBox(width: context.space(8)),
                                Expanded(
                                  flex: 2,
                                  child: _field(context.l10n.outputPrice, rows[i].output, number: true),
                                ),
                                IconButton(
                                  tooltip: context.l10n.removeModel,
                                  onPressed: rows.length == 1
                                      ? null
                                      : () => setState(() {
                                          rows.removeAt(i).dispose();
                                        }),
                                  icon: Icon(AppIcons.circleMinus, size: context.iconSize(18)),
                                ),
                              ];
                              // On phones the id gets its own line.
                              if (box.maxWidth < 440) {
                                return Column(
                                  children: [
                                    id,
                                    SizedBox(height: context.space(8)),
                                    Row(children: prices),
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(flex: 3, child: id),
                                  SizedBox(width: context.space(8)),
                                  ...prices,
                                ],
                              );
                            },
                          ),
                        ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => setState(() => rows.add(_ModelRow())),
                          icon: Icon(AppIcons.plus, size: context.iconSize(18)),
                          label: AdminText(context.l10n.addModel),
                        ),
                      ),
                      SizedBox(height: context.space(8)),
                      _label(context.l10n.imageGenerationOptional),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _field(context.l10n.imageModel, imageModel, hint: context.l10n.eGGptImage1),
                          ),
                          SizedBox(width: context.space(8)),
                          Expanded(flex: 2, child: _field(context.l10n.creditsImage, imagePrice, number: true)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.space(14)),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: AdminText(context.l10n.cancel)),
                  SizedBox(width: context.space(8)),
                  FilledButton.icon(
                    onPressed: saving ? null : _save,
                    icon: saving
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(AppIcons.check, size: context.iconSize(18)),
                    label: AdminText(context.l10n.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 8)),
    child: AdminText(
      text,
      style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
    ),
  );

  Widget _field(String label, TextEditingController c, {String? hint, bool obscure = false, bool number = false}) =>
      TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        decoration: InputDecoration(labelText: label, hintText: hint),
      );
}
