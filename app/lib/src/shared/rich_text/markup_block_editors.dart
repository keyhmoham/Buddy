import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_chip.dart';
import '../../design/widgets/app_text_field.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import 'markup_document.dart';
import 'rich_post_content.dart';

/// A table as a grid of cells, its first row the header, with buttons to
/// add or remove rows and columns.
class TableEditor extends StatelessWidget {
  const TableEditor({super.key, required this.block, required this.onChanged});
  final DesignBlock block;
  final VoidCallback onChanged;

  void _addRow() {
    final width = block.cells.isEmpty ? 2 : block.cells.first.length;
    block.cells.add([for (var i = 0; i < width; i++) TextEditingController()..addListener(onChanged)]);
    onChanged();
  }

  void _addColumn() {
    for (final (i, row) in block.cells.indexed) {
      row.add(TextEditingController(text: i == 0 ? appL10n.column(row.length + 1) : '')..addListener(onChanged));
    }
    onChanged();
  }

  void _removeRow(int r) {
    if (block.cells.length <= 2) return;
    for (final c in block.cells.removeAt(r)) {
      c.dispose();
    }
    onChanged();
  }

  void _removeColumn(int col) {
    if (block.cells.first.length <= 1) return;
    for (final row in block.cells) {
      row.removeAt(col).dispose();
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cols = block.cells.isEmpty ? 0 : block.cells.first.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: ShapeDecoration(
              shape: context.style.shapeOf(
                context.corners(12),
                side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .7)),
              ),
            ),
            child: Column(
              children: [
                for (final (r, row) in block.cells.indexed)
                  Container(
                    color: r == 0 ? scheme.primary.withValues(alpha: .1) : null,
                    child: Row(
                      children: [
                        for (final (c, cell) in row.indexed)
                          Container(
                            width: 150,
                            decoration: BoxDecoration(
                              border: BorderDirectional(
                                end: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
                                bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
                              ),
                            ),
                            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 12)),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _Cell(controller: cell, hint: r == 0 ? context.l10n.header : '', bold: r == 0),
                                ),
                                if (r == 0 && cols > 1)
                                  RoundAction(
                                    icon: AppIcons.close,
                                    tooltip: context.l10n.removeColumn,
                                    iconSize: 16,
                                    onPressed: () => _removeColumn(c),
                                  ),
                              ],
                            ),
                          ),
                        SizedBox(
                          width: 44,
                          child: r == 0 || block.cells.length <= 2
                              ? null
                              : RoundAction(
                                  icon: AppIcons.circleMinus,
                                  tooltip: context.l10n.removeRow,
                                  iconSize: 18,
                                  onPressed: () => _removeRow(r),
                                ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: context.space(6)),
        Wrap(
          spacing: context.space(4),
          children: [
            TextButton.icon(
              onPressed: _addRow,
              icon: Icon(AppIcons.rows3, size: context.iconSize(18)),
              label: Text(context.l10n.addRow),
            ),
            TextButton.icon(
              onPressed: _addColumn,
              icon: Icon(AppIcons.columns3, size: context.iconSize(18)),
              label: Text(context.l10n.addColumn),
            ),
          ],
        ),
      ],
    );
  }
}

/// A cell to write in, with no frame but the table's own lines.
class _Cell extends StatelessWidget {
  const _Cell({required this.controller, required this.hint, required this.bold});
  final TextEditingController controller;
  final String hint;
  final bool bold;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    style: TextStyle(fontSize: context.text.body, fontWeight: bold ? context.weight(600) : null),
    decoration: InputDecoration(
      hintText: hint,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 12)),
    ),
  );
}

/// A chart's points, each a label and a value, with the chart drawn below.
class ChartEditor extends StatelessWidget {
  const ChartEditor({super.key, required this.block, required this.onChanged});
  final DesignBlock block;
  final VoidCallback onChanged;

  void _add() {
    block.points.add((
      TextEditingController(text: appL10n.item(block.points.length + 1))..addListener(onChanged),
      TextEditingController(text: '10')..addListener(onChanged),
    ));
    onChanged();
  }

  void _remove(int i) {
    if (block.points.length <= 1) return;
    final (l, v) = block.points.removeAt(i);
    l.dispose();
    v.dispose();
    onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Named once, above both columns.
      Row(
        children: [
          Expanded(flex: 3, child: AppFieldLabel(context.l10n.label)),
          SizedBox(width: context.space(8)),
          Expanded(flex: 2, child: AppFieldLabel(context.l10n.value)),
          SizedBox(width: context.metrics.tap),
        ],
      ),
      for (final (i, (label, value)) in block.points.indexed)
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: AppTextField(controller: label, hint: context.l10n.label),
              ),
              SizedBox(width: context.space(8)),
              Expanded(
                flex: 2,
                child: AppTextField(
                  controller: value,
                  hint: context.l10n.value,
                  keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  formatters: [FilteringTextInputFormatter.allow(RegExp('[-0-9.]'))],
                  error: value.text.trim().isEmpty || num.tryParse(value.text.trim()) != null
                      ? null
                      : context.l10n.notANumber,
                ),
              ),
              RoundAction(
                icon: AppIcons.circleMinus,
                tooltip: context.l10n.removePoint,
                iconSize: 18,
                onPressed: block.points.length <= 1 ? null : () => _remove(i),
              ),
            ],
          ),
        ),
      TextButton.icon(
        onPressed: _add,
        icon: Icon(AppIcons.plus, size: context.iconSize(18)),
        label: Text(context.l10n.addPoint),
      ),
      SizedBox(height: context.space(4)),
      RichPostContent(block.toMarkup()),
    ],
  );
}

/// An image, video or audio address with its preview.
class MediaEditor extends StatelessWidget {
  const MediaEditor({super.key, required this.block, required this.autofocus});
  final DesignBlock block;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final url = block.url.text.trim();
    final valid = Uri.tryParse(url)?.hasScheme ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: block.url,
          label: context.l10n.address,
          hint: 'https://…',
          error: url.isEmpty || valid ? null : context.l10n.enterAFullWebAddress,
          autofocus: autofocus,
          keyboard: TextInputType.url,
          end: IconButton(
            tooltip: context.l10n.paste,
            icon: Icon(AppIcons.clipboardPaste, size: context.iconSize(18)),
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text?.trim() ?? '';
              if (text.isNotEmpty) block.url.text = text;
            },
          ),
        ),
        SizedBox(height: context.space(8)),
        if (valid)
          RichPostContent(block.toMarkup())
        else
          Text(
            context.l10n.pasteAWebAddressOnPublish,
            style: TextStyle(fontSize: context.text.small, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
      ],
    );
  }
}

/// An info card: who or what it is about, and its look.
class CardEditor extends StatelessWidget {
  const CardEditor({super.key, required this.block, required this.autofocus, required this.onChanged});
  final DesignBlock block;
  final bool autofocus;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final hint = switch (block.cardKind) {
      'user' => '@handle',
      'agent' => context.l10n.agentName,
      'tool' => context.l10n.appName,
      _ => context.l10n.workspaceName,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: context.space(6),
          children: [
            for (final (kind, label, icon) in designCardKinds)
              AppChip(
                label: context.l10n.data(label),
                icon: icon,
                selected: block.cardKind == kind,
                onTap: () {
                  block.cardKind = kind;
                  onChanged();
                },
              ),
          ],
        ),
        SizedBox(height: context.space(8)),
        AppTextField(controller: block.target, label: context.l10n.about2, hint: hint, autofocus: autofocus),
        if (block.target.text.trim().isNotEmpty) ...[
          SizedBox(height: context.space(8)),
          RichPostContent(block.toMarkup()),
        ],
      ],
    );
  }
}
