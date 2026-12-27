import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import 'app_inputs.dart';

/// Rows of name/value pairs (HTTP headers, environment variables).
class AppPairsEditor extends StatefulWidget {
  const AppPairsEditor({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.hint,
    this.keyHint = 'Name',
    this.valueHint = 'Value',
    this.obscureValues = false,
  });
  final String label;
  final String? hint;
  final Map<String, String> initial;
  final ValueChanged<Map<String, String>> onChanged;
  final String keyHint;
  final String valueHint;
  final bool obscureValues;

  @override
  State<AppPairsEditor> createState() => _AppPairsEditorState();
}

class _AppPairsEditorState extends State<AppPairsEditor> {
  final rows = <(TextEditingController, TextEditingController)>[];

  @override
  void initState() {
    super.initState();
    for (final e in widget.initial.entries) {
      rows.add((TextEditingController(text: e.key), TextEditingController(text: e.value)));
    }
  }

  @override
  void dispose() {
    for (final (k, v) in rows) {
      k.dispose();
      v.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged({
    for (final (k, v) in rows)
      if (k.text.trim().isNotEmpty) k.text.trim(): v.text,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(widget.label, hint: widget.hint),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: rows[i].$1,
                    onChanged: (_) => _emit(),
                    decoration: InputDecoration(isDense: true, hintText: widget.keyHint),
                  ),
                ),
                SizedBox(width: context.space(8)),
                Expanded(
                  child: TextField(
                    controller: rows[i].$2,
                    obscureText: widget.obscureValues,
                    onChanged: (_) => _emit(),
                    decoration: InputDecoration(isDense: true, hintText: widget.valueHint),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.remove,
                  onPressed: () {
                    final (k, v) = rows.removeAt(i);
                    k.dispose();
                    v.dispose();
                    setState(() {});
                    _emit();
                  },
                  icon: const Icon(AppIcons.circleMinus),
                ),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: () => setState(() => rows.add((TextEditingController(), TextEditingController()))),
          icon: Icon(AppIcons.plus, size: context.iconSize(18)),
          label: Text(context.l10n.add(widget.keyHint.toLowerCase())),
        ),
      ],
    );
  }
}
