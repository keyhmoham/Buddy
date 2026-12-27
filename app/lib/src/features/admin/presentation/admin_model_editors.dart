import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_format.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

class ModelEditorDialog extends StatefulWidget {
  const ModelEditorDialog({super.key, 
    required this.providers,
    required this.provider,
    required this.onSave,
    this.model,
  });

  final List<Map<String, dynamic>> providers;
  final Map<String, dynamic> provider;
  final Map<String, dynamic>? model;
  final Future<dynamic> Function(Map<String, dynamic>) onSave;

  @override
  State<ModelEditorDialog> createState() => _ModelEditorDialogState();
}

class _ModelEditorDialogState extends State<ModelEditorDialog> {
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
    input = TextEditingController(
      text: ledgerUsdField(asJsonNum(model['input_price'])),
    );
    output = TextEditingController(
      text: ledgerUsdField(asJsonNum(model['output_price'])),
    );
    final label = modelPurpose(model);
    purpose = modelKinds.firstWhere((k) => k.$2 == label).$1;
    disabled = model['disabled'] == true;
    final stored = asJsonMap(model['units']);
    for (final fields in unitFields.values) {
      for (final (key, quoted, scale) in fields) {
        final v = asJsonNum(stored[key]) * scale;
        units[quoted] = TextEditingController(
          text: v > 0
              ? compactDecimal(v / ledgerUnitsPerUsd, decimals: 10)
              : '',
        );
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

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: AdminText(text)));

  Future<void> save() async {
    final modelId = id.text.trim();
    final tokens = tokenPriced.contains(purpose);
    final inputUnits = tokens
        ? parseUsdToLedger(input.text.isEmpty ? '0' : input.text)
        : 0;
    final outputUnits = tokens
        ? parseUsdToLedger(output.text.isEmpty ? '0' : output.text)
        : 0;
    if (modelId.isEmpty || inputUnits == null || outputUnits == null) {
      _say(
        context.l10n.enterTheProviderModelIdAnd,
      );
      return;
    }
    // Prices other than tokens: dollars per quoted unit in, ledger units per
    // stored unit out.
    Map<String, dynamic>? nextUnits;
    for (final (key, quoted, scale)
        in unitFields[purpose] ?? const <(String, String, double)>[]) {
      final raw = units[quoted]!.text.trim().replaceFirst(RegExp(r'^\$'), '');
      if (raw.isEmpty) continue;
      final usd = double.tryParse(raw.replaceAll(',', ''));
      if (usd == null || usd < 0) {
        _say(context.l10n.aDollarAmountEG0(quoted));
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
    final provider = widget.providers.firstWhere(
      (p) => '${p['id']}' == providerId,
      orElse: () => widget.provider,
    );
    final models = asJsonMaps(provider['models']);
    if (models.any(
      (m) => '${m['id']}' == modelId && '${m['id']}' != previousId,
    )) {
      _say(context.l10n.isAlreadyListed(modelId));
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
    bool sameUnits(Map<String, dynamic> a, Map<String, dynamic> b) =>
        {...a.keys, ...b.keys}.every(
          (k) => k == 'second_by'
              ? jsonEncode(a[k]) == jsonEncode(b[k])
              : asJsonNum(a[k]) == asJsonNum(b[k]),
        );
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
      _say(context.l10n.couldNotSaveModel(error));
      setState(() => saving = false);
    }
  }

  static const _purposeHints = {
    'chat': 'Agents can use this as their main reasoning model.',
    'decision':
        'Used for app selection, routing, progress, and completion checks. Agents cannot use it as their main model.',
    'embedding':
        'Turns memories into vectors for semantic recall. Agents cannot use it as their main model.',
    'image':
        'Makes images: the node\'s image model and the developer API. Priced per image, by its tokens, or both.',
    'video': 'Makes videos for the developer API, priced per second.',
    'speech':
        'Turns text into speech for Talk (Admin → AI → Voice) and the developer API, priced per character.',
    'transcription':
        'Turns audio into text for Talk (Admin → AI → Voice) and the developer API, priced per minute.',
    'live':
        'Optional realtime speech-to-speech model for Talk. Prefer separate Speech + Transcription for the local sidecar.',
    'rerank':
        'Reranks search results for the developer API, priced per search.',
  };

  Widget _priceField(TextEditingController c, String label, String hint) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      );

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650, maxHeight: 760),
      child: SingleChildScrollView(
        padding: context.insets(const EdgeInsets.all(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: AdminText(
                    editing ? context.l10n.editModel : context.l10n.addModel,
                    style: TextStyle(
                      fontSize: context.text.title,
                      fontWeight: context.weight(700),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            if ('${previous['source'] ?? ''}'.isNotEmpty) ...[
              SizedBox(height: context.space(4)),
              AdminText(
                previous['markup'] is num
                    ? context.l10n.importedFromAtItsPriceTyping("${previous['source']}", compactDecimal(asJsonNum(previous['markup'])))
                    : context.l10n.importedFrom("${previous['source']}"),
                style: TextStyle(
                  fontSize: context.text.small,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            SizedBox(height: context.space(18)),
            DropdownButtonFormField<String>(
              initialValue: providerId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.l10n.provider,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final p in widget.providers)
                  DropdownMenuItem(
                    value: '${p['id']}',
                    child: AdminText(
                      '${p['name']} · ${p['kind']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: editing
                  ? null
                  : (value) => setState(() => providerId = value!),
            ),
            SizedBox(height: context.space(14)),
            TextField(
              controller: id,
              decoration: InputDecoration(
                labelText: context.l10n.modelId,
                hintText: 'gpt-4.1',
                helperText: context.l10n.exactlyAsTheProviderNamesIt,
                border: const OutlineInputBorder(),
              ),
            ),
            SizedBox(height: context.space(14)),
            TextField(
              controller: name,
              decoration: InputDecoration(
                labelText: context.l10n.displayNameOptional,
                hintText: 'GPT-4.1',
                border: const OutlineInputBorder(),
              ),
            ),
            SizedBox(height: context.space(18)),
            AppChoiceField<String>(
              label: context.l10n.whatThisModelIsFor,
              value: purpose,
              onChanged: (value) => setState(() => purpose = value),
              choices: [
                for (final (value, label) in modelKinds)
                  AppChoice(
                    value,
                    value == 'chat' ? context.l10n.agentModel : label,
                    hint: _purposeHints[value],
                  ),
              ],
            ),
            SizedBox(height: context.space(18)),
            if (tokenPriced.contains(purpose))
              Row(
                children: [
                  Expanded(
                    child: _priceField(input, context.l10n.input1mTokens, '2.50'),
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: _priceField(output, context.l10n.output1mTokens, '10.00'),
                  ),
                ],
              ),
            for (final (_, quoted, _)
                in unitFields[purpose] ??
                    const <(String, String, double)>[]) ...[
              SizedBox(height: context.space(12)),
              _priceField(units[quoted]!, quoted, '0.04'),
            ],
            SizedBox(height: context.space(14)),
            AppSwitchCard(
              icon: AppIcons.eyeOff,
              title: disabled ? context.l10n.disabled : context.l10n.offered,
              subtitle: disabled
                  ? context.l10n.hiddenFromNewAgentsThePickers
                  : context.l10n.offeredForNewAgentsThePickers,
              value: disabled,
              onChanged: (v) => setState(() => disabled = v),
            ),
            SizedBox(height: context.space(22)),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(context),
                  child: AdminText(context.l10n.cancel),
                ),
                SizedBox(width: context.space(8)),
                FilledButton.icon(
                  onPressed: saving ? null : save,
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(AppIcons.save, size: context.iconSize(18)),
                  label: AdminText(saving ? context.l10n.saving : context.l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Picks the Vercel provider and the markup for an import.
class ImportVercelDialog extends StatefulWidget {
  const ImportVercelDialog({super.key, required this.providers, this.markup});
  final List<Map<String, dynamic>> providers;

  /// The markup of the last import, offered again.
  final double? markup;

  @override
  State<ImportVercelDialog> createState() => _ImportVercelDialogState();
}

class _ImportVercelDialogState extends State<ImportVercelDialog> {
  late String providerId = '${widget.providers.first['id']}';
  late final markup = TextEditingController(
    text: widget.markup == null ? '' : compactDecimal(widget.markup!),
  );
  String? error;

  @override
  void dispose() {
    markup.dispose();
    super.dispose();
  }

  void submit() {
    final v = double.tryParse(markup.text.trim().replaceFirst('%', ''));
    if (v == null || v < 0 || v > 1000) {
      setState(
        () => error = context.l10n.enterAMarkupBetween0And,
      );
      return;
    }
    Navigator.pop(context, (providerId, v));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(AppIcons.download),
    title: AdminText(context.l10n.importFromVercel),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminText(
            context.l10n.bringsVercelAiGatewaySModels,
          ),
          SizedBox(height: context.space(16)),
          if (widget.providers.length > 1) ...[
            AppChoiceField<String>(
              label: context.l10n.into,
              value: providerId,
              onChanged: (v) => setState(() => providerId = v),
              choices: [
                for (final p in widget.providers)
                  AppChoice(
                    '${p['id']}',
                    '${p['name']}',
                    icon: AppIcons.hub,
                  ),
              ],
            ),
            SizedBox(height: context.space(16)),
          ],
          TextField(
            controller: markup,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: context.l10n.markup,
              suffixText: '%',
              hintText: '20',
              errorText: error,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: AdminText(context.l10n.cancel),
      ),
      FilledButton(onPressed: submit, child: AdminText(context.l10n.importLabel)),
    ],
  );
}

/// A Save bar that appears once something changed.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, 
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
                    child: AdminText(
                      message,
                      style: TextStyle(
                        color: scheme.onInverseSurface,
                        fontWeight: context.weight(600),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : onReset,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.inversePrimary,
                    ),
                    child: AdminText(context.l10n.reset),
                  ),
                  SizedBox(width: context.space(4)),
                  FilledButton.icon(
                    onPressed: busy ? null : onSave,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(AppIcons.save, size: context.iconSize(18)),
                    label: AdminText(busy ? context.l10n.saving : context.l10n.save),
                  ),
                ],
              ),
            ),
    );
  }
}

class PricingEditor extends StatefulWidget {
  const PricingEditor({
    super.key,
    required this.settings,
    required this.onSave,
    required this.onModels,
  });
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
      'storage_gb_month': p.containsKey('storage_gb_month')
          ? usd(p['storage_gb_month'])
          : .05,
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

  Widget rate(String key, String label, String hint, IconData icon) =>
      AppAmountField(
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
    final palette = adminPalette(context);
    final hourly = [
      AdminChartSlice(
        context.l10n.agentTime,
        values['agent_per_minute']! * 60,
        palette[0],
        display: '\$${(values['agent_per_minute']! * 60).toStringAsFixed(2)}',
      ),
      AdminChartSlice(
        context.l10n.projectComputer,
        values['sandbox.per_minute']! * 60,
        palette[1],
        display: '\$${(values['sandbox.per_minute']! * 60).toStringAsFixed(2)}',
      ),
      AdminChartSlice(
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
          SaveBar(
            dirty: dirty,
            busy: busy,
            onSave: save,
            onReset: () => setState(() => values = _initial()),
          ),
          AdminSectionCard(
            title: context.l10n.anHourOfBusyWorkCosts,
            icon: AppIcons.clock,
            subtitle:
                context.l10n.agentTimeItsProjectComputerAnd,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminText(
                  '\$${hourly.fold<double>(0, (sum, s) => sum + s.value).toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 34,
                    letterSpacing: -.8,
                    fontWeight: context.weight(700),
                  ),
                ),
                SizedBox(height: context.space(12)),
                AdminStackedBar(slices: hourly, height: 18),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.baseRates,
            icon: AppIcons.tag,
            subtitle: context.l10n.whatUsersPayPerMinute,
            child: Column(
              children: [
                rate(
                  'agent_per_minute',
                  context.l10n.agentTime,
                  context.l10n.whileAnAgentWorks,
                  AppIcons.bot,
                ),
                SizedBox(height: context.space(22)),
                rate(
                  'sandbox.per_minute',
                  context.l10n.projectComputer,
                  context.l10n.whileTheComputerIsAwake,
                  AppIcons.monitor,
                ),
                SizedBox(height: context.space(22)),
                rate(
                  'tool.per_minute',
                  context.l10n.apps,
                  context.l10n.whileOneRuns,
                  AppIcons.wrench,
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.developerStorage,
            icon: AppIcons.cloud,
            subtitle:
                context.l10n.whatADeveloperApiOrganizationPays,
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
          AdminSectionCard(
            title: context.l10n.modelTokens,
            icon: AppIcons.brain,
            subtitle: context.l10n.inputAndOutputPricesAreSet,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: widget.onModels,
                icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
                label: AdminText(context.l10n.editModelPrices),
              ),
            ),
          ),
          SizedBox(height: context.space(16)),
          AppSwitchCard(
            icon: AppIcons.filter,
            title: context.l10n.perResourceRates,
            subtitle:
                context.l10n.chargeExtraForEachVcpuGb,
            value: advanced,
            onChanged: (v) => setState(() => advanced = v),
          ),
          if (advanced) ...[
            SizedBox(height: context.space(16)),
            AdminSectionCard(
              title: context.l10n.projectComputer,
              icon: AppIcons.monitor,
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
            AdminSectionCard(
              title: context.l10n.apps,
              icon: AppIcons.wrench,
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
