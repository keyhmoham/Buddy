import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/app_form.dart';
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: context.space(6),
      runSpacing: context.space(6),
      children: [
        for (final k in kinds)
          Tooltip(
            message: context.l10n.add(k.label.toLowerCase()),
            child: Material(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onAdd(k),
                child: Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 9)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(k.icon, size: context.iconSize(17), color: scheme.primary),
                      SizedBox(width: context.space(6)),
                      Text(
                        k.label,
                        style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(600)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Bold, italic, strikethrough, code, link and mention for the text being
/// edited; each wraps (or unwraps) the selection.
class FormatBar extends StatelessWidget {
  const FormatBar({super.key, required this.controller, required this.onLink});
  final MarkupTextController controller;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget button(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      iconSize: context.iconSize(19),
      onPressed: onTap,
      icon: Icon(icon),
    );
    // Inside the text fields' tap region: tapping a button keeps the field
    // focused, its selection and the phone's keyboard.
    return TextFieldTapRegion(
      child: Container(
        decoration: ShapeDecoration(
          color: ThemeRoles.wellFill(context),
          shape: context.style.shapeOf(context.corners(16)),
        ),
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 0,
          runSpacing: 0,
          children: [
            button(AppIcons.bold, context.l10n.boldCtrlB, () => controller.toggleWrap('**', '**')),
            button(AppIcons.italic, context.l10n.italicCtrlI, () => controller.toggleWrap('*', '*')),
            button(AppIcons.strikethrough, context.l10n.strikethrough, () => controller.toggleWrap('~~', '~~')),
            button(AppIcons.code, context.l10n.inlineCode, () => controller.toggleWrap('`', '`', placeholder: 'code')),
            button(AppIcons.link, context.l10n.link2, onLink),
            button(AppIcons.at, context.l10n.mention, () => controller.insert('@')),
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
              child: Text(
                context.l10n.selectTextThenFormatIt,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
