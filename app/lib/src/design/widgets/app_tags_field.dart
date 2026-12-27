import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import 'app_inputs.dart';

/// A list of short values entered one at a time and shown as removable
/// chips, instead of a comma-separated text box.
class AppTagsField extends StatefulWidget {
  const AppTagsField({
    super.key,
    required this.label,
    required this.values,
    required this.onChanged,
    this.hint,
    this.suggestions = const [],
  });
  final String label;
  final String? hint;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  /// Values offered as one-tap chips.
  final List<String> suggestions;

  @override
  State<AppTagsField> createState() => _AppTagsFieldState();
}

class _AppTagsFieldState extends State<AppTagsField> {
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final next = [...widget.values];
    for (final part in raw.split(',')) {
      final value = part.trim();
      if (value.isNotEmpty && !next.contains(value)) next.add(value);
    }
    input.clear();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final offered = widget.suggestions.where((s) => !widget.values.contains(s)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(widget.label, hint: widget.hint),
        if (widget.values.isNotEmpty) ...[
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              for (final v in widget.values)
                InputChip(label: Text(v), onDeleted: () => widget.onChanged([...widget.values]..remove(v))),
            ],
          ),
          SizedBox(height: context.space(10)),
        ],
        TextField(
          controller: input,
          onSubmitted: _add,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            isDense: true,
            hintText: context.l10n.typeAndPressEnter,
            suffixIcon: IconButton(
              tooltip: context.l10n.add2,
              onPressed: () => _add(input.text),
              icon: const Icon(AppIcons.plus),
            ),
          ),
        ),
        if (offered.isNotEmpty) ...[
          SizedBox(height: context.space(10)),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              for (final s in offered)
                ActionChip(
                  avatar: Icon(AppIcons.plus, size: context.iconSize(16)),
                  label: Text(s),
                  onPressed: () => _add(s),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
