import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/skeleton.dart';
import 'admin_calls.dart';
import 'admin_widgets.dart';

/// Creates or edits an agent (or, with a non-agent kind, a tool's name and
/// rate). The backbone is chosen from the node's configured models.
class AgentForm extends StatefulWidget {
  const AgentForm(
      {super.key, required this.initial, required this.lookup, required this.editing});
  final Map<String, dynamic> initial;
  final AdminLookup lookup;
  final bool editing;
  @override
  State<AgentForm> createState() => _AgentFormState();
}

class _AgentFormState extends State<AgentForm> {
  final formKey = GlobalKey<FormState>();
  late final name =
      TextEditingController(text: '${widget.initial['name'] ?? ''}');
  late final description =
      TextEditingController(text: '${widget.initial['description'] ?? ''}');
  late final instructions =
      TextEditingController(text: '${widget.initial['instructions'] ?? ''}');
  late final Map<String, dynamic> cost = asJsonMap(widget.initial['cost']);
  late double rate =
      ledgerToUsd(asJsonNum(cost['per_minute'] ?? widget.initial['_cost'] ?? 0))
          .toDouble();
  late String provider = '${widget.initial['provider'] ?? ''}';
  late String model = '${widget.initial['model'] ?? ''}';
  List<Map<String, dynamic>> providers = const [];
  bool loading = true;

  String get kind =>
      '${widget.initial['kind'] ?? widget.initial['_kind'] ?? 'agent'}';
  bool get agent => kind == 'agent';

  @override
  void initState() {
    super.initState();
    if (!agent) {
      loading = false;
      return;
    }
    widget.lookup('llm', 'llm_providers_list', const {}).then((value) {
      if (!mounted) return;
      final list = (asJsonMap(value)['providers'] is List
              ? asJsonMap(value)['providers'] as List
              : const <dynamic>[])
          .map(asJsonMap)
          .where((p) => p['enabled'] != false)
          .toList();
      setState(() {
        providers = list;
        loading = false;
        // Agents may store the provider's kind or name: match it to an id.
        final match = list.where((p) =>
            '${p['id']}' == provider ||
            '${p['kind']}' == provider ||
            '${p['name']}' == provider);
        if (match.isNotEmpty) provider = '${match.first['id']}';
      });
    }).catchError((_) {
      if (mounted) setState(() => loading = false);
    });
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    instructions.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _models(String providerId) {
    final p = providers.where((p) => '${p['id']}' == providerId).firstOrNull;
    final models =
        p?['models'] is List ? p!['models'] as List : const <dynamic>[];
    return models.map(asJsonMap).where((m) {
      final caps = m['capabilities'] is List
          ? (m['capabilities'] as List).map((c) => '$c').toList()
          : const <String>[];
      return !caps
          .any((c) => c.contains('embedding') || c.contains('decision'));
    }).toList();
  }

  void submit() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final i = widget.initial;
    final perMinute = usdToLedger(rate);
    final costChanged = perMinute != asJsonNum(cost['per_minute']).round();
    if (!widget.editing) {
      Navigator.pop(context, {
        'kind': kind,
        'name': name.text.trim(),
        if (description.text.trim().isNotEmpty)
          'description': description.text.trim(),
        if (agent && instructions.text.trim().isNotEmpty)
          'instructions': instructions.text,
        if (agent && provider.isNotEmpty) 'provider': provider,
        if (agent && model.isNotEmpty) 'model': model,
        if (perMinute > 0) 'cost': {...cost, 'per_minute': perMinute},
      });
      return;
    }
    final body = <String, dynamic>{'bot': i['bot']};
    if (name.text.trim() != '${i['name'] ?? ''}') {
      body['name'] = name.text.trim();
    }
    if (agent && instructions.text != '${i['instructions'] ?? ''}') {
      body['instructions'] = instructions.text;
    }
    // Only a changed backbone is sent, so saving a rename never pins an
    // agent that follows the default model to today's default.
    if (agent && model != '${i['model'] ?? ''}') {
      body['provider'] = provider;
      body['model'] = model;
    }
    if (costChanged) body['cost'] = {...cost, 'per_minute': perMinute};
    Navigator.pop(context, body);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final models = _models(provider);
    final noun = agent ? 'agent' : 'app';
    return AppFormFrame(
      formKey: formKey,
      icon: agent ? AppIcons.bot : AppIcons.wrench,
      title: widget.editing ? context.l10n.edit4(noun) : context.l10n.newLabel(noun),
      subtitle: agent
          ? context.l10n.itsNameHowItWorksThe
          : context.l10n.itsNameAndWhatItCosts,
      submit: widget.editing ? context.l10n.save : context.l10n.create2(noun),
      onSubmit: submit,
      children: [
        TextFormField(
          controller: name,
          decoration: InputDecoration(
              labelText: context.l10n.name,
              prefixIcon: const Icon(AppIcons.tag),
              hintText: agent ? context.l10n.researchAnalyst : null),
          validator: (v) => (v ?? '').trim().isEmpty ? context.l10n.giveItAName : null,
        ),
        if (!widget.editing)
          TextFormField(
            controller: description,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
                labelText: context.l10n.shortDescription,
                hintText: context.l10n.whatPeopleHireItFor,
                alignLabelWithHint: true),
          ),
        if (agent)
          TextFormField(
            controller: instructions,
            minLines: 4,
            maxLines: 10,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: context.l10n.instructions,
                hintText:
                    context.l10n.youAreACarefulResearchAnalyst,
                helperText:
                    context.l10n.charactersItsSystemPrompt(instructions.text.length),
                alignLabelWithHint: true),
          ),
        if (agent)
          loading
              ? const SkeletonField()
              : providers.isEmpty
                  ? AdminText(
                      context.l10n.noLlmProviderIsEnabledYet,
                      style: TextStyle(color: scheme.onSurfaceVariant))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          AppChoiceField<String>(
                            label: context.l10n.provider,
                            value: provider,
                            onChanged: (v) => setState(() {
                              provider = v;
                              model = '';
                            }),
                            choices: [
                              for (final p in providers)
                                AppChoice('${p['id']}', '${p['name']}',
                                    icon: AppIcons.hub),
                            ],
                          ),
                          SizedBox(height: context.space(18)),
                          AppChoiceField<String>(
                            label: context.l10n.model,
                            hint: provider.isEmpty
                                ? context.l10n.pickAProviderFirstOrKeep
                                : null,
                            value: model,
                            onChanged: (v) => setState(() => model = v),
                            choices: [
                              AppChoice('', context.l10n.platformDefault,
                                  icon: AppIcons.refreshCw),
                              for (final m in models)
                                AppChoice(
                                    '${m['id']}', '${m['name'] ?? m['id']}'),
                              if (model.isNotEmpty &&
                                  !models.any((m) => '${m['id']}' == model))
                                AppChoice(model, '$model (current)'),
                            ],
                          ),
                        ]),
        AppAmountField(
          label: context.l10n.pricePerMinute,
          hint: rate == 0
              ? context.l10n.usesThePlatformSRateFrom(agent ? 'agent' : 'app')
              : context.l10n.creditsAMinuteOnTopOf(compactDecimal(rate * 100)),
          value: rate,
          max: 1,
          step: .01,
          unit: '\$',
          presets: const [0, .02, .05, .1, .25],
          presetLabel: (v) =>
              v == 0 ? context.l10n.platformRate : '\$${v.toStringAsFixed(2)}',
          format: (v) =>
              v == 0 ? context.l10n.platformRate : context.l10n.min2(compactDecimal(v)),
          onChanged: (v) => setState(() => rate = v),
        ),
      ],
    );
  }
}

class PublishForm extends StatefulWidget {
  const PublishForm({super.key, required this.initial, required this.lookup});
  final Map<String, dynamic> initial;
  final AdminLookup lookup;
  @override
  State<PublishForm> createState() => _PublishFormState();
}

class _PublishFormState extends State<PublishForm> {
  late final name =
      TextEditingController(text: '${widget.initial['name'] ?? ''}');
  late final description =
      TextEditingController(text: '${widget.initial['description'] ?? ''}');
  double price = 0;
  String category = '';
  List<String> categories = const [];

  @override
  void initState() {
    super.initState();
    widget.lookup('settings', 'get', const {}).then((value) {
      final list = asJsonMap(value)['categories'];
      if (mounted && list is List) {
        setState(() => categories = list.map((c) => '$c').toList()..sort());
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = '${widget.initial['type'] ?? 'agent'}';
    return AppFormFrame(
      icon: AppIcons.store,
      title: context.l10n.listInTheMarket,
      subtitle:
          context.l10n.howThisAppearsToPeopleBrowsing(type),
      submit: context.l10n.publish,
      onSubmit: name.text.trim().isEmpty
          ? null
          : () => Navigator.pop(context, {
                'bot': widget.initial['bot'],
                'type': type,
                'name': name.text.trim(),
                if (description.text.trim().isNotEmpty)
                  'description': description.text.trim(),
                if (price > 0) 'price': creditsToLedger(price),
                if (category.isNotEmpty) 'category': category,
              }),
      children: [
        TextField(
          controller: name,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              labelText: context.l10n.listingTitle,
              prefixIcon: const Icon(AppIcons.tag)),
        ),
        TextField(
          controller: description,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(
              labelText: context.l10n.description,
              hintText: context.l10n.whatItDoesAndWhoIt,
              alignLabelWithHint: true),
        ),
        if (categories.isNotEmpty)
          AppChoiceField<String>(
            label: context.l10n.category,
            value: category,
            onChanged: (v) => setState(() => category = v),
            choices: [
              AppChoice('', context.l10n.none),
              for (final c in categories)
                AppChoice(c, '${c[0].toUpperCase()}${c.substring(1)}'),
            ],
          ),
        AppAmountField(
          label: context.l10n.price,
          hint: price == 0
              ? context.l10n.freeToAddUsageIsStill
              : context.l10n.paidOnceWhenAdded(formatLedgerUsd(creditsToLedger(price))),
          value: price,
          max: 5000,
          step: 10,
          decimals: 0,
          unit: 'credits',
          presets: const [0, 50, 100, 500, 1000],
          presetLabel: (v) => v == 0 ? context.l10n.free : compactDecimal(v),
          format: (v) => v == 0 ? context.l10n.free : '${compactDecimal(v)} ${appL10n.data('credits')}',
          onChanged: (v) => setState(() => price = v),
        ),
      ],
    );
  }
}

class DenyForm extends StatefulWidget {
  const DenyForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<DenyForm> createState() => _DenyFormState();
}

class _DenyFormState extends State<DenyForm> {
  String reason = 'Description is unclear';
  final note = TextEditingController();

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.initial['_name'] ?? ''}';
    return AppFormFrame(
      icon: AppIcons.blocked,
      destructive: true,
      title: context.l10n.denyNameQuestion(name.isEmpty ? context.l10n.thisListing : name),
      subtitle: context.l10n.theOwnerSeesWhyAndCan,
      submit: context.l10n.denyListing,
      onSubmit: reason == 'Other' && note.text.trim().isEmpty
          ? null
          : () => Navigator.pop(context, {
                ...clean(widget.initial),
                'reason': [
                  if (reason != 'Other') reason,
                  if (note.text.trim().isNotEmpty) note.text.trim(),
                ].join(' — '),
              }),
      children: [
        AppChoiceField<String>(
          label: context.l10n.reason,
          value: reason,
          onChanged: (v) => setState(() => reason = v),
          choices: [
            AppChoice('Description is unclear', context.l10n.unclearDescription),
            AppChoice('Does not work as described', context.l10n.doesNotWork),
            AppChoice('Price is not justified', context.l10n.priceTooHigh),
            AppChoice('Violates the content policy', context.l10n.policyViolation),
            AppChoice('Duplicates an existing listing', context.l10n.duplicate),
            AppChoice('Other', context.l10n.other),
          ],
        ),
        TextField(
          controller: note,
          minLines: 2,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              labelText: reason == 'Other'
                  ? context.l10n.reason
                  : context.l10n.adviceForTheOwnerOptional,
              alignLabelWithHint: true),
        ),
      ],
    );
  }
}
