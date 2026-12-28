import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_charts.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import 'admin_format.dart';

class ModelForm extends StatefulWidget {
  const ModelForm({super.key, required this.providers, required this.provider, required this.onSave, this.model});

  final List<Map<String, dynamic>> providers;
  final Map<String, dynamic> provider;
  final Map<String, dynamic>? model;
  final Future<dynamic> Function(Map<String, dynamic>) onSave;

  @override
  State<ModelForm> createState() => _ModelFormState();
}

class _ModelFormState extends State<ModelForm> {
  late String providerId;
  late String purpose;
  late bool disabled;
  late final String previousId;
  late final TextEditingController id;
  late final TextEditingController name;
  late final TextEditingController input;
  late final TextEditingController output;
  final units = <String, TextEditingController>{};
  bool saving = false;

  bool get editing => widget.model != null;
  Map<String, dynamic> get previous => widget.model ?? const {};

  @override
  void initState() {
    super.initState();
    final model = previous;
    providerId = '${widget.provider['id']}';
    previousId = '${model['id'] ?? ''}';
    id = TextEditingController(text: previousId);
    name = TextEditingController(text: '${model['name'] ?? ''}');
    input = TextEditingController(text: ledgerUsdField(asJsonNum(model['input_price'])));
    output = TextEditingController(text: ledgerUsdField(asJsonNum(model['output_price'])));
    final label = modelPurpose(model);
    purpose = modelKinds.firstWhere((k) => k.$2 == label).$1;
    disabled = model['disabled'] == true;
    final stored = asJsonMap(model['units']);
    for (final fields in unitFields.values) {
      for (final (key, quoted, scale) in fields) {
        final v = asJsonNum(stored[key]) * scale;
        units[quoted] = TextEditingController(text: v > 0 ? compactDecimal(v / ledgerUnitsPerUsd, decimals: 10) : '');
      }
    }
  }

  @override
  void dispose() {
    id.dispose();
    name.dispose();
    input.dispose();
    output.dispose();
    for (final c in units.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final modelId = id.text.trim();
    final tokens = tokenPriced.contains(purpose);
    final inputUnits = tokens ? parseUsdToLedger(input.text.isEmpty ? '0' : input.text) : 0;
    final outputUnits = tokens ? parseUsdToLedger(output.text.isEmpty ? '0' : output.text) : 0;
    if (modelId.isEmpty || inputUnits == null || outputUnits == null) {
      tell(context.l10n.enterTheProviderModelIdAnd);
      return;
    }
    // Prices other than tokens: dollars per quoted unit in, ledger units per
    // stored unit out.
    Map<String, dynamic>? nextUnits;
    for (final (key, quoted, scale) in unitFields[purpose] ?? const <(String, String, double)>[]) {
      final raw = units[quoted]!.text.trim().replaceFirst(RegExp(r'^\$'), '');
      if (raw.isEmpty) continue;
      final usd = double.tryParse(raw.replaceAll(',', ''));
      if (usd == null || usd < 0) {
        tell(context.l10n.aDollarAmountEG0(quoted));
        return;
      }
      if (usd > 0) {
        final v = (usd * ledgerUnitsPerUsd / scale * 100).round() / 100;
        nextUnits = {...?nextUnits, key: v};
      }
    }
    final before = asJsonMap(previous['units']);
    // A video priced by resolution keeps those prices while its rate is left
    // as it was.
    if (purpose == 'video' &&
        before['second_by'] != null &&
        asJsonNum(nextUnits?['second']) == asJsonNum(before['second'])) {
      nextUnits = {...?nextUnits, 'second_by': before['second_by']};
    }
    final provider = widget.providers.firstWhere((p) => '${p['id']}' == providerId, orElse: () => widget.provider);
    final models = asJsonMaps(provider['models']);
    if (models.any((m) => '${m['id']}' == modelId && '${m['id']}' != previousId)) {
      tell(context.l10n.isAlreadyListed(modelId));
      return;
    }
    // What an import recorded (source, tags, inputs) stays; a price typed by
    // hand is no longer the source's price plus a markup.
    final kept = {...previous}
      ..remove('_provider')
      ..remove('name')
      ..remove('capabilities')
      ..remove('units')
      ..remove('unpriced')
      ..remove('disabled');
    bool sameUnits(Map<String, dynamic> a, Map<String, dynamic> b) => {
      ...a.keys,
      ...b.keys,
    }.every((k) => k == 'second_by' ? jsonEncode(a[k]) == jsonEncode(b[k]) : asJsonNum(a[k]) == asJsonNum(b[k]));
    final repriced =
        editing &&
        (asJsonNum(previous['input_price']) != inputUnits ||
            asJsonNum(previous['output_price']) != outputUnits ||
            !sameUnits(before, nextUnits ?? const {}));
    if (repriced) {
      kept
        ..remove('markup')
        ..remove('base_input_price')
        ..remove('base_output_price')
        ..remove('base_units');
    }
    final priced = inputUnits > 0 || outputUnits > 0 || nextUnits != null;
    final next = <String, dynamic>{
      ...kept,
      'id': modelId,
      if (name.text.trim().isNotEmpty) 'name': name.text.trim(),
      'input_price': inputUnits,
      'output_price': outputUnits,
      'units': ?nextUnits,
      'capabilities': [purpose],
      // Imported without a price, it is served once one is set.
      if (previous['unpriced'] == true && !priced) 'unpriced': true,
      if (disabled) 'disabled': true,
    };
    final nextModels = <Map<String, dynamic>>[
      for (final current in models)
        if ('${current['id']}' == previousId) next else current,
      if (!editing) next,
    ];
    setState(() => saving = true);
    try {
      await widget.onSave({...provider, 'models': nextModels});
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      tell(context.l10n.couldNotSaveModel(errorText(error)));
      setState(() => saving = false);
    }
  }

  static const _purposeHints = {
    'chat': 'Agents can use this as their main reasoning model.',
    'decision':
        'Used for app selection, routing, progress, and completion checks. Agents cannot use it as their main model.',
    'embedding': 'Turns memories into vectors for semantic recall. Agents cannot use it as their main model.',
    'image': 'Makes images: the node\'s image model and the developer API. Priced per image, by its tokens, or both.',
    'video': 'Makes videos for the developer API, priced per second.',
    'speech': 'Turns text into speech for Talk (Admin → AI → Voice) and the developer API, priced per character.',
    'transcription': 'Turns audio into text for Talk (Admin → AI → Voice) and the developer API, priced per minute.',
    'live':
        'Optional realtime speech-to-speech model for Talk. Prefer separate Speech + Transcription for the local sidecar.',
    'rerank': 'Reranks search results for the developer API, priced per search.',
  };

  Widget _price(TextEditingController c, String label, String hint) => AppTextField(
    controller: c,
    label: context.l10n.data(label),
    hint: hint,
    keyboard: const TextInputType.numberWithOptions(decimal: true),
  );

  @override
  Widget build(BuildContext context) {
    final from = '${previous['source'] ?? ''}';
    return AppFormFrame(
      title: editing ? context.l10n.editModel : context.l10n.addModel,
      subtitle: from.isEmpty
          ? ''
          : previous['markup'] is num
          ? context.l10n.importedFromAtItsPriceTyping(from, compactDecimal(asJsonNum(previous['markup'])))
          : context.l10n.importedFrom(from),
      submit: context.l10n.save,
      busy: saving,
      onSubmit: save,
      children: [
        ListCard(
          children: [
            if (editing)
              QuietTile(
                icon: AppIcons.hub,
                label: context.l10n.provider,
                trailing: Text(_providerName(providerId), style: AppRow.subtitleStyle(context)),
              )
            else
              SettingsChoiceRow<String>(
                icon: AppIcons.hub,
                label: context.l10n.provider,
                value: providerId,
                onChanged: (v) => setState(() => providerId = v),
                choices: [
                  for (final p in widget.providers) AppChoice('${p['id']}', '${p['name']}', hint: '${p['kind']}'),
                ],
              ),
            SettingsChoiceRow<String>(
              icon: AppIcons.brain,
              label: context.l10n.whatThisModelIsFor,
              value: purpose,
              onChanged: (v) => setState(() => purpose = v),
              choices: [
                for (final (value, label) in modelKinds)
                  AppChoice(
                    value,
                    context.l10n.data(value == 'chat' ? context.l10n.agentModel : label),
                    hint: switch (_purposeHints[value]) {
                      final hint? => context.l10n.data(hint),
                      _ => null,
                    },
                  ),
              ],
            ),
            QuietSwitchTile(
              icon: AppIcons.eye,
              label: context.l10n.offered,
              subtitle: disabled
                  ? context.l10n.hiddenFromNewAgentsThePickers
                  : context.l10n.offeredForNewAgentsThePickers,
              value: !disabled,
              onChanged: (v) => setState(() => disabled = !v),
            ),
          ],
        ),
        AppTextField(
          controller: id,
          label: context.l10n.modelId,
          hint: 'gpt-4.1',
          help: context.l10n.exactlyAsTheProviderNamesIt,
          code: true,
        ),
        AppTextField(controller: name, label: context.l10n.displayNameOptional, hint: 'GPT-4.1'),
        if (tokenPriced.contains(purpose))
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _price(input, context.l10n.input1mTokens, '2.50')),
              SizedBox(width: context.space(12)),
              Expanded(child: _price(output, context.l10n.output1mTokens, '10.00')),
            ],
          ),
        for (final (_, quoted, _) in unitFields[purpose] ?? const <(String, String, double)>[])
          _price(units[quoted]!, quoted, '0.04'),
      ],
    );
  }

  String _providerName(String id) =>
      widget.providers.where((p) => '${p['id']}' == id).map((p) => '${p['name']}').firstOrNull ?? id;
}

/// Picks the Vercel provider and the markup for an import.
class ImportVercelForm extends StatefulWidget {
  const ImportVercelForm({super.key, required this.providers, this.markup});
  final List<Map<String, dynamic>> providers;

  /// The markup of the last import, offered again.
  final double? markup;

  @override
  State<ImportVercelForm> createState() => _ImportVercelFormState();
}

class _ImportVercelFormState extends State<ImportVercelForm> {
  late String providerId = '${widget.providers.first['id']}';
  late final markup = TextEditingController(text: widget.markup == null ? '' : compactDecimal(widget.markup!));
  String? error;

  @override
  void dispose() {
    markup.dispose();
    super.dispose();
  }

  void submit() {
    final v = double.tryParse(markup.text.trim().replaceFirst('%', ''));
    if (v == null || v < 0 || v > 1000) {
      setState(() => error = context.l10n.enterAMarkupBetween0And);
      return;
    }
    Navigator.pop(context, (providerId, v));
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.importFromVercel,
    subtitle: context.l10n.bringsVercelAiGatewaySModels,
    submit: context.l10n.importLabel,
    onSubmit: submit,
    children: [
      if (widget.providers.length > 1)
        AppChoiceList<String>(
          value: providerId,
          onChanged: (v) => setState(() => providerId = v),
          choices: [for (final p in widget.providers) AppChoice('${p['id']}', '${p['name']}', icon: AppIcons.hub)],
        ),
      AppTextField(
        controller: markup,
        label: context.l10n.markupPercent,
        hint: '20',
        error: error,
        autofocus: true,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: (_) => submit(),
      ),
    ],
  );
}

/// A Save bar that appears once something changed.
class SaveBar extends StatelessWidget {
  const SaveBar({
    super.key,
    required this.dirty,
    required this.busy,
    required this.onSave,
    required this.onReset,
    this.message = 'You have unsaved changes',
  });
  final bool dirty;
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback onReset;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: context.motion(220),
      child: !dirty
          ? const SizedBox(width: double.infinity, key: ValueKey('clean'))
          : Container(
              key: const ValueKey('dirty'),
              margin: context.insets(const EdgeInsets.only(bottom: 16)),
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(18, 8, 8, 8)),
              decoration: ShapeDecoration(
                color: scheme.inverseSurface,
                shape: context.style.shapeOf(context.corners(999)),
              ),
              child: Row(
                children: [
                  Icon(AppIcons.notebookPen, color: scheme.onInverseSurface),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: ConsoleText(
                      message,
                      style: TextStyle(color: scheme.onInverseSurface, fontWeight: context.weight(600)),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : onReset,
                    style: TextButton.styleFrom(foregroundColor: scheme.inversePrimary),
                    child: ConsoleText(context.l10n.reset),
                  ),
                  SizedBox(width: context.space(4)),
                  FilledButton.icon(
                    onPressed: busy ? null : onSave,
                    icon: busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(AppIcons.save, size: context.iconSize(18)),
                    label: ConsoleText(busy ? context.l10n.saving : context.l10n.save),
                  ),
                ],
              ),
            ),
    );
  }
}

class PricingEditor extends StatefulWidget {
  const PricingEditor({super.key, required this.settings, required this.onSave, required this.onModels});
  final Map<String, dynamic> settings;
  final Future<dynamic> Function(Map<String, dynamic>) onSave;
  final VoidCallback onModels;

  @override
  State<PricingEditor> createState() => _PricingEditorState();
}

class _PricingEditorState extends State<PricingEditor> {
  /// Base rates in dollars per minute, resource rates in credits per minute.
  late Map<String, double> values = _initial();
  bool advanced = false;
  bool busy = false;

  Map<String, double> _initial() {
    final p = asJsonMap(widget.settings['pricing']);
    final sandbox = asJsonMap(p['sandbox']);
    final tool = asJsonMap(p['tool']);
    double usd(dynamic v) => ledgerToUsd(asJsonNum(v)).toDouble();
    double credits(dynamic v) => ledgerToCredits(asJsonNum(v)).toDouble();
    return {
      'agent_per_minute': usd(p['agent_per_minute']),
      'sandbox.per_minute': usd(sandbox['per_minute']),
      'tool.per_minute': usd(tool['per_minute']),
      'sandbox.cpu_per_min': credits(sandbox['cpu_per_min']),
      'sandbox.memory_per_gb_min': credits(sandbox['memory_per_gb_min']),
      'sandbox.disk_per_gb_min': credits(sandbox['disk_per_gb_min']),
      'tool.cpu_per_min': credits(tool['cpu_per_min']),
      'tool.memory_per_gb_min': credits(tool['memory_per_gb_min']),
      'tool.disk_per_gb_min': credits(tool['disk_per_gb_min']),
      // Dollars per GB-month; a node that never set it charges the default.
      'storage_gb_month': p.containsKey('storage_gb_month') ? usd(p['storage_gb_month']) : .05,
    };
  }

  @override
  void initState() {
    super.initState();
    advanced = values.entries
        .where((e) => e.key.contains('.') && !e.key.endsWith('per_minute'))
        .any((e) => e.value > 0);
  }

  bool get dirty {
    final initial = _initial();
    return values.entries.any((e) => (initial[e.key]! - e.value).abs() > 1e-9);
  }

  Future<void> save() async {
    int usd(String key) => usdToLedger(values[key]!);
    int credits(String key) => creditsToLedger(values[key]!);
    setState(() => busy = true);
    try {
      await widget.onSave({
        'agent_per_minute': usd('agent_per_minute'),
        'sandbox': {
          'per_minute': usd('sandbox.per_minute'),
          'cpu_per_min': credits('sandbox.cpu_per_min'),
          'memory_per_gb_min': credits('sandbox.memory_per_gb_min'),
          'disk_per_gb_min': credits('sandbox.disk_per_gb_min'),
        },
        'tool': {
          'per_minute': usd('tool.per_minute'),
          'cpu_per_min': credits('tool.cpu_per_min'),
          'memory_per_gb_min': credits('tool.memory_per_gb_min'),
          'disk_per_gb_min': credits('tool.disk_per_gb_min'),
        },
        'storage_gb_month': usd('storage_gb_month'),
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget rate(String key, String label, String hint, IconData icon) => AppAmountField(
    label: label,
    hint: context.l10n.anHour(hint, (values[key]! * 60).toStringAsFixed(2)),
    value: values[key]!,
    max: 1,
    step: .01,
    decimals: 4,
    unit: context.l10n.min,
    presets: const [.01, .02, .05, .1, .25],
    presetLabel: usd,
    format: (v) => '${usd(v)} / min',
    onChanged: (v) => setState(() => values[key] = v),
  );

  Widget resource(String key, String label, String unit) => AppAmountField(
    label: label,
    value: values[key]!,
    max: 5,
    step: .1,
    decimals: 2,
    unit: 'credits',
    presets: const [0, .5, 1, 2],
    presetLabel: (v) => v == 0 ? context.l10n.none : compactDecimal(v),
    format: (v) => v == 0 ? context.l10n.none : context.l10n.crMin(compactDecimal(v), unit),
    onChanged: (v) => setState(() => values[key] = v),
  );

  @override
  Widget build(BuildContext context) {
    final palette = chartPalette(context);
    final hourly = [
      ChartSlice(
        context.l10n.agentTime,
        values['agent_per_minute']! * 60,
        palette[0],
        display: '\$${(values['agent_per_minute']! * 60).toStringAsFixed(2)}',
      ),
      ChartSlice(
        context.l10n.projectComputer,
        values['sandbox.per_minute']! * 60,
        palette[1],
        display: '\$${(values['sandbox.per_minute']! * 60).toStringAsFixed(2)}',
      ),
      ChartSlice(
        context.l10n.apps,
        values['tool.per_minute']! * 60,
        palette[3],
        display: '\$${(values['tool.per_minute']! * 60).toStringAsFixed(2)}',
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SaveBar(dirty: dirty, busy: busy, onSave: save, onReset: () => setState(() => values = _initial())),
          ConsoleSection(
            title: context.l10n.anHourOfBusyWorkCosts,
            subtitle: context.l10n.agentTimeItsProjectComputerAnd,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConsoleText(
                  '\$${hourly.fold<double>(0, (sum, s) => sum + s.value).toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 34, fontWeight: context.weight(700)),
                ),
                SizedBox(height: context.space(12)),
                StackedBar(slices: hourly, height: 18),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          ConsoleSection(
            title: context.l10n.baseRates,
            subtitle: context.l10n.whatUsersPayPerMinute,
            child: Column(
              children: [
                rate('agent_per_minute', context.l10n.agentTime, context.l10n.whileAnAgentWorks, AppIcons.bot),
                SizedBox(height: context.space(22)),
                rate(
                  'sandbox.per_minute',
                  context.l10n.projectComputer,
                  context.l10n.whileTheComputerIsAwake,
                  AppIcons.monitor,
                ),
                SizedBox(height: context.space(22)),
                rate('tool.per_minute', context.l10n.apps, context.l10n.whileOneRuns, AppIcons.wrench),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          ConsoleSection(
            title: context.l10n.developerStorage,
            subtitle: context.l10n.whatADeveloperApiOrganizationPays,
            child: AppAmountField(
              label: context.l10n.storage,
              value: values['storage_gb_month']!,
              max: 1,
              step: .01,
              decimals: 3,
              unit: context.l10n.gbMonth,
              presets: const [0, .02, .05, .1],
              presetLabel: (v) => v == 0 ? context.l10n.free : usd(v),
              format: (v) => v == 0 ? context.l10n.free : '${usd(v)} / GB-month',
              onChanged: (v) => setState(() => values['storage_gb_month'] = v),
            ),
          ),
          SizedBox(height: context.space(16)),
          ConsoleSection(
            title: context.l10n.modelTokens,
            subtitle: context.l10n.inputAndOutputPricesAreSet,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: widget.onModels,
                icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
                label: ConsoleText(context.l10n.editModelPrices),
              ),
            ),
          ),
          SizedBox(height: context.space(16)),
          AppSwitchCard(
            icon: AppIcons.filter,
            title: context.l10n.perResourceRates,
            subtitle: context.l10n.chargeExtraForEachVcpuGb,
            value: advanced,
            onChanged: (v) => setState(() => advanced = v),
          ),
          if (advanced) ...[
            SizedBox(height: context.space(16)),
            ConsoleSection(
              title: context.l10n.projectComputer,
              subtitle: context.l10n.extraCreditsPerMinutePerUnit,
              child: Column(
                children: [
                  resource('sandbox.cpu_per_min', 'vCPU', 'vCPU'),
                  SizedBox(height: context.space(20)),
                  resource('sandbox.memory_per_gb_min', 'RAM', 'GB'),
                  SizedBox(height: context.space(20)),
                  resource('sandbox.disk_per_gb_min', context.l10n.disk, 'GB'),
                ],
              ),
            ),
            SizedBox(height: context.space(16)),
            ConsoleSection(
              title: context.l10n.apps,
              subtitle: context.l10n.extraCreditsPerMinutePerUnit,
              child: Column(
                children: [
                  resource('tool.cpu_per_min', 'vCPU', 'vCPU'),
                  SizedBox(height: context.space(20)),
                  resource('tool.memory_per_gb_min', 'RAM', 'GB'),
                  SizedBox(height: context.space(20)),
                  resource('tool.disk_per_gb_min', context.l10n.disk, 'GB'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
