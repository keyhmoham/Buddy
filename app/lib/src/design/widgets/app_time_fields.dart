import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import 'app_inputs.dart';

/// When something lapses: never, after a preset period, or on a picked date.
class AppExpiryField extends StatelessWidget {
  const AppExpiryField({super.key, required this.label, required this.value, required this.onChanged, this.hint});
  final String label;
  final String? hint;

  /// null means never.
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final presets = {'7 days': 7, '30 days': 30, '90 days': 90};
    int? daysAway(DateTime d) => (d.difference(DateTime(now.year, now.month, now.day)).inHours / 24).round();
    final current = value == null ? null : daysAway(value!);
    final isPreset = current != null && presets.values.contains(current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, hint: hint),
        Wrap(
          spacing: context.space(8),
          runSpacing: context.space(8),
          children: [
            ChoiceChip(
              selected: value == null,
              avatar: Icon(AppIcons.infinity, size: context.iconSize(18)),
              showCheckmark: false,
              label: Text(context.l10n.never),
              onSelected: (_) => onChanged(null),
            ),
            for (final p in presets.entries)
              ChoiceChip(
                selected: current == p.value,
                label: Text(p.key),
                onSelected: (_) => onChanged(DateTime(now.year, now.month, now.day).add(Duration(days: p.value))),
              ),
            ChoiceChip(
              selected: value != null && !isPreset,
              avatar: Icon(AppIcons.calendar, size: context.iconSize(18)),
              showCheckmark: false,
              label: Text(
                value != null && !isPreset
                    ? MaterialLocalizations.of(context).formatMediumDate(value!)
                    : context.l10n.pickADate,
              ),
              onSelected: (_) async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: value ?? now.add(const Duration(days: 14)),
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 3650)),
                );
                if (picked != null) onChanged(picked);
              },
            ),
          ],
        ),
        if (value != null) ...[
          SizedBox(height: context.space(8)),
          Text(
            context.l10n.lapsesOn(MaterialLocalizations.of(context).formatFullDate(value!)),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

/// A duration picked from common presets, in seconds.
class AppDurationField extends StatelessWidget {
  const AppDurationField({
    super.key,
    required this.label,
    required this.seconds,
    required this.onChanged,
    this.hint,
    this.presets = const [300, 900, 3600, 21600, 86400, 604800],
  });
  final String label;
  final String? hint;
  final int? seconds;
  final ValueChanged<int> onChanged;
  final List<int> presets;

  static String format(int seconds) {
    if (seconds % 604800 == 0) {
      final w = seconds ~/ 604800;
      return '$w week${w == 1 ? '' : 's'}';
    }
    if (seconds % 86400 == 0) {
      final d = seconds ~/ 86400;
      return '$d day${d == 1 ? '' : 's'}';
    }
    if (seconds % 3600 == 0) {
      final h = seconds ~/ 3600;
      return '$h hour${h == 1 ? '' : 's'}';
    }
    if (seconds % 60 == 0) return '${seconds ~/ 60} min';
    return '$seconds s';
  }

  @override
  Widget build(BuildContext context) {
    final options = <int>{...presets, ?seconds}.toList()..sort();
    return AppChoiceField<int>(
      label: label,
      hint: hint,
      value: seconds,
      onChanged: onChanged,
      choices: [for (final s in options) AppChoice(s, format(s))],
    );
  }
}
