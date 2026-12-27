import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/theme_roles.dart';
import 'app_dialog.dart';
import 'app_inputs.dart';

/// Picks a number with a slider, − / + steps and preset chips. The value
/// itself is a button that opens exact entry for the rare precise figure.
class AppAmountField extends StatelessWidget {
  const AppAmountField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.format,
    this.hint,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.presets = const [],
    this.presetLabel,
    this.unit,
    this.decimals = 2,
  });

  final String label;
  final String? hint;
  final double value;
  final ValueChanged<double> onChanged;

  /// How the value is shown, e.g. `500 credits` or `$0.12 / min`.
  final String Function(double) format;
  final double min;
  final double max;
  final double step;
  final List<double> presets;

  /// Optional custom chip text for a preset (e.g. 0 → "Free").
  final String? Function(double)? presetLabel;

  /// Suffix shown in exact entry, e.g. `credits`.
  final String? unit;
  final int decimals;

  double _snap(double v) {
    final snapped = (v / step).round() * step;
    return double.parse(snapped.toStringAsFixed(decimals)).clamp(min, double.infinity);
  }

  Future<void> _exact(BuildContext context) async {
    final controller = TextEditingController(
      text: value == value.roundToDouble() ? value.round().toString() : value.toStringAsFixed(decimals),
    );
    final result = await showAppDialog<double>(
      context: context,
      builder: (context) {
        void submit() {
          final parsed = double.tryParse(controller.text.trim().replaceAll(',', ''));
          if (parsed == null || parsed < min) return;
          Navigator.pop(context, parsed);
        }

        return AlertDialog(
          icon: const Icon(AppIcons.filter),
          title: Text(label),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: context.l10n.exactValue,
              suffixText: unit == null ? null : context.l10n.data(unit!),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
            FilledButton(onPressed: submit, child: Text(context.l10n.setLabel)),
          ],
        );
      },
    );
    controller.dispose();
    if (result != null) {
      onChanged(double.parse(result.toStringAsFixed(decimals)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = math.max(max, value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(
          label,
          hint: hint,
          trailing: Material(
            color: ThemeRoles.selectedFill(context),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => _exact(context),
              child: Padding(
                padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        format(value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.text.body,
                          fontWeight: context.weight(700),
                          color: ThemeRoles.selectedInk(context),
                        ),
                      ),
                    ),
                    SizedBox(width: context.space(6)),
                    Icon(AppIcons.pencil, size: context.iconSize(15), color: ThemeRoles.selectedInk(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: context.l10n.less,
              onPressed: value <= min ? null : () => onChanged(_snap(value - step)),
              icon: const Icon(AppIcons.minus),
            ),
            Expanded(
              child: Slider(value: value.clamp(min, top), min: min, max: top, onChanged: (v) => onChanged(_snap(v))),
            ),
            IconButton.filledTonal(
              tooltip: context.l10n.more,
              onPressed: () => onChanged(_snap(value + step)),
              icon: const Icon(AppIcons.plus),
            ),
          ],
        ),
        if (presets.isNotEmpty) ...[
          SizedBox(height: context.space(6)),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              for (final p in presets)
                ChoiceChip(
                  selected: (p - value).abs() < step / 2,
                  label: Text(presetLabel?.call(p) ?? format(p)),
                  onSelected: (_) => onChanged(p),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
