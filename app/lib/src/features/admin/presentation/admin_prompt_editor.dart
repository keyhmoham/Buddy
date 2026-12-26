import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import 'admin_cards.dart';
import 'admin_model_editors.dart';
import 'admin_widgets.dart';

class PromptEditor extends StatefulWidget {
  const PromptEditor({super.key, required this.value, required this.onSave});
  final String value;
  final Future<dynamic> Function(String) onSave;
  @override
  State<PromptEditor> createState() => _PromptEditorState();
}

class _PromptEditorState extends State<PromptEditor> {
  late final TextEditingController controller;
  bool busy = false;
  static const limit = 20000;
  static const snippets = {
    'Reply in the user’s language': 'Always answer in the user’s language.',
    'No invented facts':
        'Never invent facts, figures or dates; say when you are not sure.',
    'Cite sources': 'Cite the source of every figure you use.',
    'Ask before spending':
        'Ask before any action that spends more than 100 credits.',
    'Be concise': 'Keep answers short and lead with the conclusion.',
  };

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.value);
    controller.addListener(_changed);
  }

  void _changed() => setState(() {});
  @override
  void dispose() {
    controller.removeListener(_changed);
    controller.dispose();
    super.dispose();
  }

  void _insert(String line) {
    final text = controller.text.trimRight();
    controller.text = text.isEmpty ? line : '$text\n$line';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final length = controller.text.trim().length;
    // Roughly four characters a token for English text.
    final tokens = (length / 4).ceil();
    final over = length > limit;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SaveBar(
            dirty: controller.text != widget.value,
            busy: busy || over,
            message: over
                ? context.l10n.tooLongShortenToCharactersTo(limit)
                : context.l10n.youHaveUnsavedChanges,
            onReset: () => controller.text = widget.value,
            onSave: () async {
              setState(() => busy = true);
              try {
                await widget.onSave(controller.text);
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
          ),
          AdminGrid(
            maxColumns: 3,
            minTileWidth: 200,
            children: [
              AdminStatCard(
                label: context.l10n.length,
                value: '$length',
                hint: context.l10n.ofCharacters(limit),
                icon: AppIcons.textAlignStart,
                progress: length / limit,
                tone: over ? AppColors.dangerOf(context) : null,
              ),
              AdminStatCard(
                label: context.l10n.tokensPerTurn,
                value: '≈$tokens',
                hint: context.l10n.paidOnEveryAgentTurn,
                icon: AppIcons.coins,
                tone: tokens > 1500 ? AppColors.warningOf(context) : AppColors.successOf(context),
              ),
              AdminStatCard(
                label: context.l10n.rules,
                value:
                    '${controller.text.split('\n').where((l) => l.trim().isNotEmpty).length}',
                hint: context.l10n.nonEmptyLines,
                icon: AppIcons.listChecks,
                tone: AppColors.cyanOf(context),
              ),
            ],
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.platformRules,
            icon: AppIcons.fileText,
            subtitle:
                context.l10n.addedToEveryAgentSInstructions,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminText(context.l10n.quickAdd, style: _labelStyle(scheme)),
                SizedBox(height: context.space(8)),
                Wrap(
                  spacing: context.space(8),
                  runSpacing: context.space(8),
                  children: [
                    for (final e in snippets.entries)
                      ActionChip(
                        avatar: Icon(
                          controller.text.contains(e.value)
                              ? AppIcons.check
                              : AppIcons.plus,
                          size: context.iconSize(18),
                        ),
                        label: AdminText(e.key),
                        onPressed: controller.text.contains(e.value)
                            ? null
                            : () => _insert(e.value),
                      ),
                  ],
                ),
                SizedBox(height: context.space(16)),
                TextField(
                  controller: controller,
                  minLines: 10,
                  maxLines: 24,
                  style: const TextStyle(height: 1.5),
                  decoration: InputDecoration(
                    hintText:
                        context.l10n.alwaysAnswerInTheUserS2,
                    errorText: over ? context.l10n.overTheCharacterLimit(limit) : null,
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _labelStyle(ColorScheme scheme) => TextStyle(
  fontSize: AppText.label,
  fontWeight: FontWeight.w700,
  color: scheme.onSurfaceVariant,
);
