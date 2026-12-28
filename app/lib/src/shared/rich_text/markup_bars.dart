import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_chip.dart';
import '../../design/widgets/app_form.dart';
import '../../design/widgets/page_parts.dart';
import 'markup_document.dart';
import 'markup_text_controller.dart';

/// The blocks a post can hold, as buttons that add one.
class Palette extends StatelessWidget {
  const Palette({super.key, required this.onAdd});
  final ValueChanged<DesignKind> onAdd;

  static const kinds = [
    DesignKind.paragraph,
    DesignKind.heading,
    DesignKind.bullets,
    DesignKind.numbers,
    DesignKind.quote,
    DesignKind.table,
    DesignKind.chart,
    DesignKind.image,
    DesignKind.video,
    DesignKind.audio,
    DesignKind.card,
    DesignKind.code,
    DesignKind.divider,
  ];

  @override
  Widget build(BuildContext context) => AppChips(
    children: [
      for (final k in kinds)
        Tooltip(
          message: context.l10n.add(k.label.toLowerCase()),
          child: AppChip(label: k.label, icon: k.icon, onTap: () => onAdd(k)),
        ),
    ],
  );
}

/// Bold, italic, strikethrough, code, link and mention for the text being
/// edited; each wraps (or unwraps) the selection.
class FormatBar extends StatelessWidget {
  const FormatBar({super.key, required this.controller, required this.onLink});
  final MarkupTextController controller;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    // Inside the text fields' tap region: tapping a button keeps the field
    // focused, its selection and the phone's keyboard.
    child: Row(
      children: [
        for (final (icon, tip, on) in [
          (AppIcons.bold, context.l10n.boldCtrlB, () => controller.toggleWrap('**', '**')),
          (AppIcons.italic, context.l10n.italicCtrlI, () => controller.toggleWrap('*', '*')),
          (AppIcons.strikethrough, context.l10n.strikethrough, () => controller.toggleWrap('~~', '~~')),
          (AppIcons.code, context.l10n.inlineCode, () => controller.toggleWrap('`', '`', placeholder: 'code')),
          (AppIcons.link, context.l10n.link2, onLink),
          (AppIcons.at, context.l10n.mention, () => controller.insert('@')),
        ])
          RoundAction(icon: icon, tooltip: tip, onPressed: on, iconSize: 20),
      ],
    ),
  );
}

/// Asks for a link's text and address; null when it was called off.
Future<(String, String)?> askForLink(BuildContext context, {required String label}) async {
  final typed = await askTexts(
    context,
    title: context.l10n.addALink,
    action: context.l10n.addLink,
    fields: [
      AskField(context.l10n.address, hint: 'https://…', code: true, keyboard: TextInputType.url),
      AskField(context.l10n.text, hint: context.l10n.whatReadersSee, initial: label, optional: true),
    ],
  );
  if (typed == null) return null;
  final [url, text] = typed;
  return (text, Uri.tryParse(url)?.hasScheme ?? false ? url : 'https://$url');
}
