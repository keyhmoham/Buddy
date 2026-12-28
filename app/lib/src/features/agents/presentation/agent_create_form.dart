import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/llm_provider.dart';
import '../../../shared/pet/pet.dart';
import '../../../shared/pet/pet_creator.dart';
import '../../../shared/pet/pet_look.dart';
import '../data/agent_reads.dart';

/// Result of the structured agent creation form (tools have their own form:
/// features/tools/presentation/tool_create_form.dart). Sent to the backend which
/// validates it and renders the VM configuration server-side.
class BotFormResult {
  const BotFormResult({
    required this.name,
    required this.kind,
    required this.vmType,
    this.description = '',
    this.instructions = '',
    this.provider = '',
    this.model = '',
    this.maxTurns = 0,
    this.maxTokens = 0,
    this.skills = const [],
    this.module = '',
    this.frontend = '',
    this.widgetDsl = '',
    this.cpu = 1,
    this.memoryMb = 512,
    this.diskMb = 512,
    this.avatar = '',
  });

  final String name;
  final String kind; // agent | tool
  final String vmType;
  final String description;
  final String instructions;
  final String provider; // admin-configured LLM provider id
  final String model;
  final int maxTurns;
  final int maxTokens;
  final List<Map<String, dynamic>> skills;
  final String module;
  final String frontend;
  final String widgetDsl;
  final int cpu;
  final int memoryMb;
  final int diskMb;

  /// Its avatar: the creature someone made for it (`pet:v1:…`, see
  /// shared/pet/pet_look.dart) or a stored picture's id; "" when it has none.
  final String avatar;

  /// The same form with another avatar.
  BotFormResult withAvatar(String avatar) => BotFormResult(
    name: name,
    kind: kind,
    vmType: vmType,
    description: description,
    instructions: instructions,
    provider: provider,
    model: model,
    maxTurns: maxTurns,
    maxTokens: maxTokens,
    skills: skills,
    module: module,
    frontend: frontend,
    widgetDsl: widgetDsl,
    cpu: cpu,
    memoryMb: memoryMb,
    diskMb: diskMb,
    avatar: avatar,
  );

  /// An agent as bots.bot_detail reports it to its owner: what its form was
  /// filled with, so it opens in the editor as it is configured today.
  factory BotFormResult.fromDetail(Map<String, dynamic> detail) {
    final agent = (detail['agent'] as Map?)?.cast<String, dynamic>() ?? {};
    final resources = (detail['resources'] as Map?)?.cast<String, dynamic>() ?? {};
    String text(Object? v) => v is String ? v : '';
    int number(Object? v, int fallback) => v is num && v > 0 ? v.round() : fallback;
    final description = text(agent['description']);
    return BotFormResult(
      name: text(detail['name']),
      kind: text(detail['kind']).isEmpty ? 'agent' : text(detail['kind']),
      vmType: text(detail['vm_type']),
      description: description.isEmpty ? text(detail['description']) : description,
      instructions: text(agent['instructions']),
      provider: text(agent['provider']),
      model: text(agent['model']),
      // Unset, they read as the form's defaults: saving it unchanged then
      // changes nothing.
      maxTurns: number(agent['max_turns'], 6),
      maxTokens: number(agent['max_tokens'], 2000),
      skills: [
        for (final s in (agent['skills'] as List?) ?? const [])
          if (s is Map) s.cast<String, dynamic>(),
      ],
      cpu: number(resources['cpu'], 1),
      memoryMb: number(resources['memory_mb'], 512),
      diskMb: number(resources['disk_mb'], 512),
    );
  }
}

/// Opens the form of an agent and returns it filled in, or null when
/// cancelled. With [initial] it edits an existing agent: the form opens filled
/// with it.
Future<BotFormResult?> showCreateBotForm(BuildContext context, {BotFormResult? initial}) =>
    showAppForm<BotFormResult>(context, _CreateBotDialog(initial: initial));

class _CreateBotDialog extends ConsumerStatefulWidget {
  const _CreateBotDialog({this.initial});
  final BotFormResult? initial;
  @override
  ConsumerState<_CreateBotDialog> createState() => _CreateBotDialogState();
}

class _CreateBotDialogState extends ConsumerState<_CreateBotDialog> {
  final String kind = 'agent';
  final String vmType = 'harness';

  final name = TextEditingController();
  final description = TextEditingController();

  // Agent fields.
  final instructions = TextEditingController();
  // LLM backbone: provider + model from the admin-configured catalog.
  List<LlmProvider> get catalog => ref.read(llmCatalogProvider).value ?? const [];
  String providerId = '';
  String model = '';
  int maxTurns = 6;
  int maxTokens = 2000;
  final Set<String> capabilities = {};

  // Its creature: a new agent starts with one already waiting (a first look,
  // not an empty form); an edited one keeps what it has until it is changed.
  late PetLook look = randomPetLook();
  bool _more = false;
  bool lookChanged = false;

  // Resources.
  int cpu = 1;
  int memory = 512;
  int disk = 512;

  bool get editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      look = parsePetLook(initial.avatar) ?? defaultPetLook;
      name.text = initial.name;
      description.text = initial.description;
      instructions.text = initial.instructions;
      providerId = initial.provider;
      model = initial.model;
      if (initial.maxTurns > 0) maxTurns = initial.maxTurns.clamp(1, 30);
      if (initial.maxTokens > 0) maxTokens = initial.maxTokens;
      capabilities.addAll([
        for (final s in initial.skills)
          if (s['name'] is String) s['name'] as String,
      ]);
      cpu = initial.cpu;
      memory = initial.memoryMb;
      disk = initial.diskMb;
    }
    ref.listenManual(llmCatalogProvider, fireImmediately: true, (_, now) {
      // An agent being edited keeps its model while it is still offered.
      if (now.value case final providers? when providers.isNotEmpty && _model == null) {
        final usual = providers.firstWhere((p) => p.isDefault, orElse: () => providers.first);
        setState(() {
          providerId = usual.id;
          model = usual.models.first.id;
        });
      }
    });
  }

  LlmProvider? get _provider => catalog.where((p) => p.id == providerId).firstOrNull;

  LlmModel? get _model => _provider?.models.where((m) => m.id == model).firstOrNull;

  static const _capabilityPool = [
    ('Research', AppIcons.search),
    ('Writing', AppIcons.notebookPen),
    ('Coordination', AppIcons.hub),
    ('Coding', AppIcons.code),
    ('Reports', AppIcons.fileText),
    ('Monitoring', AppIcons.eye),
  ];

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    instructions.dispose();
    super.dispose();
  }

  bool _validate() {
    if (name.text.trim().isEmpty) return false;
    if (kind == 'agent' && instructions.text.trim().isEmpty) return false;
    if (kind == 'agent' && catalog.isNotEmpty && _model == null) return false;
    return true;
  }

  BotFormResult? _submit() {
    if (!_validate()) return null;
    return BotFormResult(
      name: name.text.trim(),
      kind: kind,
      vmType: vmType,
      description: description.text.trim(),
      instructions: instructions.text.trim(),
      provider: kind == 'agent' ? providerId : '',
      model: kind == 'agent' ? model : '',
      maxTurns: maxTurns,
      maxTokens: maxTokens,
      skills: [
        for (final c in capabilities)
          // A capability it already had keeps what it was configured with.
          widget.initial?.skills.where((s) => s['name'] == c).firstOrNull ??
              {'name': c, 'description': context.l10n.agentCapability(c), 'tools': const <String>[]},
      ],
      cpu: cpu,
      memoryMb: memory,
      diskMb: disk,
      avatar: editing && !lookChanged ? widget.initial!.avatar : look.encoded,
    );
  }

  /// The offered sizes, plus the one an edited agent has when it is not
  /// among them.
  static List<int> _withCurrent(List<int> offered, int current) =>
      offered.contains(current) ? offered : ([...offered, current]..sort());

  static String _mb(int mb) => mb >= 1024 ? '${compactDecimal(mb / 1024)} GB' : '$mb MB';

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: editing ? context.l10n.editAgent : context.l10n.createAgent,
    subtitle: editing ? context.l10n.changesApplyToItsNextConversation : context.l10n.anAssistantThatWorksInYour,
    submit: editing ? context.l10n.saveChanges : context.l10n.create,
    onSubmit: () {
      final result = _submit();
      if (result == null) {
        context.showMessage(context.l10n.pleaseCompleteTheRequiredFields);
        return;
      }
      Navigator.pop(context, result);
    },
    children: [
      _field(context, context.l10n.name, name, hint: context.l10n.eGNovaHelper, autofocus: true),
      _field(context, context.l10n.description, description, hint: context.l10n.whatDoesItDo, maxLines: 2),
      _field(
        context,
        context.l10n.instructions,
        instructions,
        hint: context.l10n.describeTheAgentSRoleGoals,
        maxLines: 5,
      ),
      ..._llmFields(context),
      ListCard(
        children: [
          AppRow(
            title: context.l10n.itsLook,
            leading: Pet(size: 44, look: look),
            end: const RowArrow(),
            onTap: _changeLook,
          ),
          QuietTile(
            icon: AppIcons.settings,
            label: context.l10n.moreSettings,
            subtitle: context.l10n.stepsAbilitiesAndItsComputer,
            trailing: Icon(
              _more ? AppIcons.chevronUp : AppIcons.chevronDown,
              size: context.iconSize(20),
              color: context.palette.muted,
            ),
            onTap: () => setState(() => _more = !_more),
          ),
        ],
      ),
      if (_more) ...[..._workFields(context), _resourcesFields(context)],
    ],
  );

  /// The creature that stands for it, made in a sheet of its own.
  Future<void> _changeLook() => showAppForm<void>(
    context,
    StatefulBuilder(
      builder: (context, redraw) => AppFormFrame(
        title: context.l10n.itsLook,
        submit: context.l10n.done,
        cancels: false,
        onSubmit: () => Navigator.pop(context),
        children: [
          PetCreator(
            value: look,
            onChanged: (next) => redraw(
              () => setState(() {
                look = next;
                lookChanged = true;
              }),
            ),
          ),
        ],
      ),
    ),
    maxWidth: 520,
  );

  List<Widget> _workFields(BuildContext context) => [
    AppAmountField(
      label: context.l10n.stepsPerTask,
      hint: context.l10n.howManyToolCallsAndReplies,
      value: maxTurns.toDouble(),
      min: 1,
      max: 30,
      step: 1,
      decimals: 0,
      presets: const [3, 6, 10, 20],
      presetLabel: (v) => '${v.round()}',
      format: (v) => '${v.round()} steps',
      onChanged: (v) => setState(() => maxTurns = v.round()),
    ),
    AppChoiceField<int>(
      label: context.l10n.replyLength,
      hint: context.l10n.theMostTokensOneReplyMay,
      value: maxTokens,
      onChanged: (v) => setState(() => maxTokens = v),
      choices: [
        AppChoice(1000, context.l10n.short1k),
        AppChoice(2000, context.l10n.normal2k),
        AppChoice(4000, context.l10n.long4k),
        AppChoice(8000, context.l10n.veryLong8k),
        if (!const [1000, 2000, 4000, 8000].contains(maxTokens)) AppChoice(maxTokens, context.l10n.custom2(maxTokens)),
      ],
    ),
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(context.l10n.capabilities),
        Wrap(
          spacing: context.space(8),
          children: [
            for (final (label, icon) in [
              ..._capabilityPool,
              // Capabilities it was given elsewhere stay choosable.
              for (final c in capabilities)
                if (!_capabilityPool.any((p) => p.$1 == c)) (c, AppIcons.puzzle),
            ])
              AppChip(
                label: context.l10n.data(label),
                icon: icon,
                selected: capabilities.contains(label),
                onTap: () => setState(() {
                  if (!capabilities.remove(label)) capabilities.add(label);
                }),
              ),
          ],
        ),
      ],
    ),
  ];

  /// Provider + model pickers for the agent's LLM backbone, with the token
  /// prices the agent's users are charged.
  List<Widget> _llmFields(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final read = ref.watch(llmCatalogProvider);
    if (read.isLoading) {
      return [const SkeletonField(), SizedBox(height: context.space(12)), const SkeletonField()];
    }
    if (catalog.isEmpty) {
      return [
        Container(
          padding: context.insets(const EdgeInsets.all(14)),
          decoration: ShapeDecoration(
            color: scheme.errorContainer.withValues(alpha: .5),
            shape: context.style.shape(AppShape.controlOf(context)),
          ),
          child: Text(
            read.hasError
                ? context.l10n.couldNotLoadLlmModels(errorText(read.error!))
                : context.l10n.noLlmProviderIsConfiguredOn,
            style: TextStyle(fontSize: context.text.label),
          ),
        ),
      ];
    }
    final provider = _provider;
    final selected = _model;
    return [
      if (catalog.length > 1)
        AppChoiceField<String>(
          label: context.l10n.provider,
          value: providerId,
          onChanged: (v) => setState(() {
            providerId = v;
            final models = _provider?.models ?? const <LlmModel>[];
            model = models.isEmpty ? '' : models.first.id;
          }),
          choices: [for (final p in catalog) AppChoice(p.id, p.name, icon: AppIcons.hub)],
        ),
      AppChoiceField<String>(
        label: context.l10n.model,
        hint: selected == null
            ? null
            : context.l10n.inputOutputPer1mTokens(
                formatLedgerUsdPerMillion(selected.inputPrice),
                formatLedgerUsdPerMillion(selected.outputPrice),
              ),
        value: model,
        onChanged: (v) => setState(() => model = v),
        choices: [
          for (final m in provider?.models ?? const <LlmModel>[]) AppChoice(m.id, m.label, icon: AppIcons.brain),
        ],
      ),
    ];
  }

  Widget _resourcesFields(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppChoiceField<int>(
        label: context.l10n.computerSize,
        hint: context.l10n.whatItsMachineIsCreatedWith,
        value: cpu,
        onChanged: (v) => setState(() => cpu = v),
        choices: [
          for (final n in _withCurrent(const [1, 2, 4], cpu)) AppChoice(n, '$n vCPU'),
        ],
      ),
      SizedBox(height: context.space(18)),
      AppChoiceField<int>(
        label: context.l10n.memory,
        value: memory,
        onChanged: (v) => setState(() => memory = v),
        choices: [
          for (final mb in _withCurrent(const [256, 512, 1024, 2048, 4096], memory)) AppChoice(mb, _mb(mb)),
        ],
      ),
      SizedBox(height: context.space(18)),
      AppChoiceField<int>(
        label: context.l10n.disk,
        value: disk,
        onChanged: (v) => setState(() => disk = v),
        choices: [
          for (final mb in _withCurrent(const [512, 1024, 4096, 10240], disk)) AppChoice(mb, _mb(mb)),
        ],
      ),
    ],
  );

  Widget _field(
    BuildContext context,
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    bool autofocus = false,
    bool mono = false,
  }) => AppTextField(
    controller: controller,
    label: label,
    hint: hint,
    code: mono,
    lines: maxLines > 1 ? 2 : 1,
    maxLines: maxLines,
    autofocus: autofocus,
  );
}
