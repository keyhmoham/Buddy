import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_text.dart';
import 'admin_model_editors.dart';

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

  /// What can be added with a tap: its name, and the rule for the agents.
  static List<(String, String)> snippets(BuildContext context) => [
    (
      inlineText(context, 'Reply in the user’s language', 'پاسخ به زبان کاربر'),
      'Always answer in the user’s language.',
    ),
    (
      inlineText(context, 'No invented facts', 'بدون اطلاعات ساختگی'),
      'Never invent facts, figures or dates; say when you are not sure.',
    ),
    (inlineText(context, 'Cite sources', 'ذکر منبع'), 'Cite the source of every figure you use.'),
    (
      inlineText(context, 'Ask before spending', 'پرسیدن پیش از خرج'),
      'Ask before any action that spends more than 100 credits.',
    ),
    (inlineText(context, 'Be concise', 'کوتاه بودن'), 'Keep answers short and lead with the conclusion.'),
  ];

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
            message: over ? context.l10n.tooLongShortenToCharactersTo(limit) : context.l10n.youHaveUnsavedChanges,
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
          ConsoleGrid(
            maxColumns: 3,
            minTileWidth: 200,
            children: [
              ConsoleFigure(
                label: context.l10n.length,
                value: '$length',
                hint: context.l10n.ofCharacters(limit),
                icon: AppIcons.textAlignStart,
                progress: length / limit,
                tone: over ? AppColors.dangerOf(context) : null,
              ),
              ConsoleFigure(
                label: context.l10n.tokensPerTurn,
                value: '≈$tokens',
                hint: context.l10n.paidOnEveryAgentTurn,
                icon: AppIcons.coins,
                tone: tokens > 1500 ? AppColors.warningOf(context) : AppColors.successOf(context),
              ),
              ConsoleFigure(
                label: context.l10n.rules,
                value: '${controller.text.split('\n').where((l) => l.trim().isNotEmpty).length}',
                hint: context.l10n.nonEmptyLines,
                icon: AppIcons.listChecks,
                tone: AppColors.cyanOf(context),
              ),
            ],
          ),
          SizedBox(height: context.space(16)),
          ConsoleSection(
            title: context.l10n.platformRules,
            subtitle: context.l10n.addedToEveryAgentSInstructions,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConsoleText(context.l10n.quickAdd, style: _labelStyle(context)),
                SizedBox(height: context.space(8)),
                Wrap(
                  spacing: context.space(8),
                  children: [
                    for (final (name, rule) in snippets(context))
                      AppChip(
                        label: name,
                        icon: controller.text.contains(rule) ? AppIcons.check : AppIcons.plus,
                        onTap: controller.text.contains(rule) ? null : () => _insert(rule),
                      ),
                  ],
                ),
                SizedBox(height: context.space(16)),
                AppTextField(
                  controller: controller,
                  hint: context.l10n.alwaysAnswerInTheUserS2,
                  error: over ? context.l10n.overTheCharacterLimit(limit) : null,
                  lines: 10,
                  maxLines: 24,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _labelStyle(BuildContext context) =>
    TextStyle(fontSize: context.text.label, fontWeight: context.weight(700), color: context.palette.secondary);
