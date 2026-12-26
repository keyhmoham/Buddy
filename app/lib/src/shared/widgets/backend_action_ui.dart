import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/billing_units.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_amount_field.dart';
import '../../design/widgets/app_form.dart';
import '../../design/widgets/app_inputs.dart';
import '../../design/widgets/app_pairs_editor.dart';
import '../../design/widgets/app_tags_field.dart';
import '../../design/widgets/app_time_fields.dart';
import 'backend_action_fields.dart';

/// Opens the standard validated action form used by every backend operation.
/// It shows as a bottom sheet on phones and a dialog elsewhere.
Future<Map<String, dynamic>?> showBackendActionForm(
  BuildContext context, {
  required String namespace,
  required String action,
  Map<String, dynamic> initialBody = const {},
}) => showAppForm<Map<String, dynamic>>(
  context,
  BackendActionDialog(
    namespace: namespace,
    action: action,
    initialBody: initialBody,
  ),
);

class BackendActionDialog extends StatefulWidget {
  const BackendActionDialog({
    super.key,
    required this.namespace,
    required this.action,
    this.initialBody = const {},
  });

  final String namespace;
  final String action;
  final Map<String, dynamic> initialBody;

  @override
  State<BackendActionDialog> createState() => _BackendActionDialogState();
}

class _BackendActionDialogState extends State<BackendActionDialog> {
  final formKey = GlobalKey<FormState>();
  late final List<Field> fields;
  bool understood = false;
  final obscured = <String>{};

  String get key => '${widget.namespace}.${widget.action}';
  bool get destructive => destructiveWords.any(widget.action.contains);

  @override
  void initState() {
    super.initState();
    final known = templates[key] ?? const <FieldTemplate>[];
    final names = <String>{
      ...widget.initialBody.keys,
      ...known.map((e) => e.name),
    };
    fields = [
      for (final name in names)
        _make(name, known.where((item) => item.name == name).firstOrNull),
    ];
    obscured.addAll(fields.where((f) => f.sensitive).map((f) => f.name));
  }

  Field _make(String name, FieldTemplate? template) {
    final hasInitial = widget.initialBody.containsKey(name);
    final initial = widget.initialBody[name];
    final lowered = name.toLowerCase();
    final type = template?.type ?? inferType(name, initial);
    final ledger = template?.ledgerCredits ?? false;
    final supplied = hasInitial && initial != null && '$initial'.isNotEmpty;
    dynamic value = initial;
    if (ledger) {
      value = initial is num ? ledgerToCredits(initial).toDouble() : 0.0;
    } else if (type == BackendFieldType.stringList) {
      value = initial is List ? initial : <dynamic>[];
    } else if (type == BackendFieldType.object) {
      value = initial is Map ? initial : <String, dynamic>{};
    } else if (type == BackendFieldType.boolean) {
      value = initial == true;
    }
    if (name == 'request_id' && !supplied) {
      value = 'req-${DateTime.now().microsecondsSinceEpoch}';
    }
    return Field(
      name: name,
      type: type,
      required: template?.required ?? false,
      sensitive:
          template?.sensitive ??
          lowered.contains('password') ||
              lowered.contains('secret') ||
              lowered.contains('token') ||
              lowered.contains('api_key'),
      ledgerCredits: ledger,
      hidden: (supplied && identifiers.contains(name)) || name == 'request_id',
      fromInitialBody: hasInitial,
      value: value,
      hint: template?.hint == null ? null : appL10n.data(template!.hint!),
    );
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.text.dispose();
    }
    super.dispose();
  }

  bool _flat(dynamic value) =>
      value is Map &&
      value.values.every((v) => v == null || v is! Map && v is! List);

  bool _jsonEditor(Field f) =>
      (f.type == BackendFieldType.object &&
          (structuredObjects.contains(f.name) || !_flat(f.value))) ||
      (f.type == BackendFieldType.stringList &&
          ((f.hint ?? '').contains('JSON') ||
              (f.value as List).any((v) => v is Map || v is List)));

  /// The value to send, or null to leave the field out.
  Object? _parse(Field f) {
    if (f.hidden) return f.value;
    if (f.ledgerCredits) {
      final credits = (f.value as num?) ?? 0;
      return credits == 0 && !f.required ? null : creditsToLedger(credits);
    }
    if (_jsonEditor(f)) {
      final raw = f.text.text.trim();
      if (raw.isEmpty) return f.fromInitialBody ? f.value : null;
      return jsonDecode(raw);
    }
    final text = f.text.text.trim();
    switch (f.type) {
      case BackendFieldType.text:
      case BackendFieldType.multiline:
        if (_choicesOf(f) != null || f.name == 'expires_at' || f.name == 'at') {
          final v = f.value;
          if (v == null || '$v'.isEmpty) return null;
          return v;
        }
        return text.isEmpty && !f.fromInitialBody ? null : f.text.text;
      case BackendFieldType.integer:
        if (f.name == 'limit' || f.name.endsWith('_sec')) return f.value;
        return text.isEmpty ? null : int.parse(text);
      case BackendFieldType.decimal:
        return text.isEmpty ? null : double.parse(text);
      case BackendFieldType.boolean:
        return f.value == true;
      case BackendFieldType.stringList:
        final list = f.value as List;
        return list.isEmpty && !f.required ? null : list;
      case BackendFieldType.object:
        final map = f.value as Map;
        return map.isEmpty && !f.fromInitialBody ? null : map;
    }
  }

  List<String>? _choicesOf(Field f) => fieldChoices['$key.${f.name}'];

  void submit() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final body = <String, dynamic>{};
    final missing = <String>[];
    try {
      for (final f in fields) {
        final value = _parse(f);
        if (value == null) {
          if (f.required) missing.add(humanLabel(f.name));
          continue;
        }
        body[f.name] = value;
      }
    } catch (error) {
      _toast(context.l10n.checkTheForm(error));
      return;
    }
    if (missing.isNotEmpty) {
      _toast(context.l10n.fillIn(missing.join(', ')));
      return;
    }
    Navigator.pop(context, body);
  }

  void _toast(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final visible = fields.where((f) => !f.hidden).toList();
    return AppFormFrame(
      formKey: formKey,
      icon: destructive
          ? AppIcons.warning
          : actionIcons[widget.namespace] ?? AppIcons.filter,
      title: appL10n.data(actionTitles[key] ?? humanLabel(widget.action)),
      subtitle: switch (actionDescriptions[key] ??
          (destructive ? 'This action can remove or disable data.' : null)) {
        final text? => appL10n.data(text),
        null => null,
      },
      destructive: destructive,
      submit: destructive
          ? context.l10n.confirm
          : widget.action.contains('create') ||
                widget.action.contains('register') ||
                widget.action.contains('request')
          ? context.l10n.create
          : context.l10n.save,
      onSubmit: destructive && !understood ? null : submit,
      children: [
        for (final f in visible) _editor(f),
        if (destructive)
          AppConfirmCheck(
            value: understood,
            onChanged: (v) => setState(() => understood = v),
            label: context.l10n.iUnderstandThisCannotBeUndone,
          ),
      ],
    );
  }

  Widget _editor(Field f) {
    final label = humanLabel(f.name);
    final choices = _choicesOf(f);
    if (choices != null) {
      final options = [
        for (final c in choices) AppChoice<String>(c, humanLabel(c)),
      ];
      final current = choices.contains('${f.value}') ? '${f.value}' : null;
      if (choices.length <= 3 && current != null) {
        return AppSegmentedField<String>(
          label: label,
          hint: f.hint,
          value: current,
          choices: options,
          onChanged: (v) => setState(() => f.value = v),
        );
      }
      return AppChoiceField<String>(
        label: label,
        hint: f.hint,
        value: current,
        choices: options,
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (f.type == BackendFieldType.boolean) {
      return AppSwitchCard(
        title: label,
        subtitle: f.hint,
        value: f.value == true,
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (f.ledgerCredits) {
      final max = switch (f.name) {
        'cap' => 50000.0,
        'price' || 'image_price' => 5000.0,
        _ => 10000.0,
      };
      return AppAmountField(
        label: label,
        hint:
            f.hint ??
            '≈ ${formatLedgerUsd(creditsToLedger((f.value as num?) ?? 0))}',
        value: ((f.value as num?) ?? 0).toDouble(),
        max: max,
        step: max >= 10000 ? 50 : 10,
        decimals: 2,
        unit: 'credits',
        presets: [
          max / 100,
          max / 20,
          max / 10,
          max / 2,
        ].map((v) => v.roundToDouble()).toList(),
        presetLabel: (v) => compactDecimal(v),
        format: (v) => '${compactDecimal(v)} ${appL10n.data('credits')}',
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (f.name == 'expires_at') {
      return AppExpiryField(
        label: label,
        hint: f.hint == null || f.hint!.contains('RFC') ? null : f.hint,
        value: DateTime.tryParse('${f.value ?? ''}')?.toLocal(),
        onChanged: (v) => setState(
          () => f.value = v == null
              ? null
              : DateTime.utc(
                  v.year,
                  v.month,
                  v.day,
                  23,
                  59,
                  59,
                ).toIso8601String(),
        ),
      );
    }
    if (f.name == 'at') {
      final parts = '${f.value ?? ''}'.split(':');
      final time = parts.length == 2
          ? TimeOfDay(
              hour: int.tryParse(parts[0]) ?? 9,
              minute: int.tryParse(parts[1]) ?? 0,
            )
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppFieldLabel(label, hint: context.l10n.runsEveryDayAtThisTime),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              ChoiceChip(
                selected: time == null,
                label: Text(context.l10n.notDaily),
                onSelected: (_) => setState(() => f.value = null),
              ),
              ActionChip(
                avatar: Icon(AppIcons.clock, size: context.iconSize(18)),
                label: Text(
                  time == null ? context.l10n.pickATime : time.format(context),
                ),
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: time ?? const TimeOfDay(hour: 9, minute: 0),
                  );
                  if (picked != null) {
                    setState(
                      () => f.value =
                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
                    );
                  }
                },
              ),
            ],
          ),
        ],
      );
    }
    if (f.type == BackendFieldType.integer && f.name.endsWith('_sec')) {
      return AppDurationField(
        label: label.replaceAll(' sec', ''),
        hint: f.hint,
        seconds: f.value is num ? (f.value as num).toInt() : null,
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (f.type == BackendFieldType.integer && f.name == 'limit') {
      f.value ??= 50;
      return AppChoiceField<int>(
        label: context.l10n.howMany,
        value: f.value as int?,
        choices: const [
          AppChoice(25, '25'),
          AppChoice(50, '50'),
          AppChoice(100, '100'),
          AppChoice(200, '200'),
        ],
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (_jsonEditor(f)) {
      if (f.text.text.isEmpty && f.value != null) {
        final v = f.value;
        if ((v is Map && v.isNotEmpty) || (v is List && v.isNotEmpty)) {
          f.text.text = const JsonEncoder.withIndent('  ').convert(v);
        }
      }
      return TextFormField(
        controller: f.text,
        minLines: 3,
        maxLines: 10,
        style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label),
        decoration: InputDecoration(
          labelText: label,
          helperText: f.hint ?? context.l10n.advancedJson,
          alignLabelWithHint: true,
        ),
        validator: (value) {
          final text = (value ?? '').trim();
          if (text.isEmpty) return f.required ? context.l10n.requiredLabel : null;
          try {
            final decoded = jsonDecode(text);
            if (f.type == BackendFieldType.object && decoded is! Map) {
              return context.l10n.useAJsonObject;
            }
            if (f.type == BackendFieldType.stringList && decoded is! List) {
              return context.l10n.useAJsonList;
            }
          } catch (_) {
            return context.l10n.notValidJson;
          }
          return null;
        },
      );
    }
    if (f.type == BackendFieldType.stringList) {
      return AppTagsField(
        label: label,
        hint: f.hint,
        values: [for (final v in f.value as List) '$v'],
        onChanged: (v) => setState(() => f.value = v),
      );
    }
    if (f.type == BackendFieldType.object) {
      return AppPairsEditor(
        label: label,
        hint: f.hint,
        obscureValues: f.sensitive,
        initial: {
          for (final e in (f.value as Map).entries) '${e.key}': '${e.value}',
        },
        onChanged: (v) => f.value = v,
      );
    }
    final numeric =
        f.type == BackendFieldType.integer ||
        f.type == BackendFieldType.decimal;
    final multiline = f.type == BackendFieldType.multiline;
    final hidden = f.sensitive && obscured.contains(f.name);
    return TextFormField(
      controller: f.text,
      obscureText: hidden,
      minLines: multiline ? 3 : 1,
      maxLines: hidden ? 1 : (multiline ? 8 : 1),
      keyboardType: switch (f.type) {
        BackendFieldType.integer => TextInputType.number,
        BackendFieldType.decimal => const TextInputType.numberWithOptions(
          decimal: true,
        ),
        _ =>
          f.name.contains('email')
              ? TextInputType.emailAddress
              : f.name.contains('url')
              ? TextInputType.url
              : TextInputType.text,
      },
      inputFormatters: numeric
          ? [
              FilteringTextInputFormatter.allow(
                RegExp(
                  f.type == BackendFieldType.integer ? r'[0-9]' : r'[0-9.]',
                ),
              ),
            ]
          : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: f.hint,
        alignLabelWithHint: multiline,
        suffixIcon: f.sensitive
            ? IconButton(
                onPressed: () => setState(
                  () => hidden ? obscured.remove(f.name) : obscured.add(f.name),
                ),
                icon: Icon(
                  hidden
                      ? AppIcons.eye
                      : AppIcons.eyeOff,
                ),
              )
            : null,
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (f.required && text.isEmpty) return context.l10n.requiredLabel;
        if (text.isEmpty) return null;
        if (f.type == BackendFieldType.integer && int.tryParse(text) == null) {
          return context.l10n.enterAWholeNumber;
        }
        if (f.type == BackendFieldType.decimal &&
            double.tryParse(text) == null) {
          return context.l10n.enterANumber;
        }
        if (f.name.contains('email') &&
            !RegExp(r'^\S+@\S+\.\S+$').hasMatch(text)) {
          return context.l10n.enterAValidEmailAddress;
        }
        return null;
      },
    );
  }
}

