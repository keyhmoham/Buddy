import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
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
    block.cells.add([
      for (var i = 0; i < width; i++)
        TextEditingController()..addListener(onChanged),
    ]);
    onChanged();
  }

  void _addColumn() {
    for (final (i, row) in block.cells.indexed) {
      row.add(
        TextEditingController(text: i == 0 ? appL10n.column(row.length + 1) : '')
          ..addListener(onChanged),
      );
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
              shape: context.style.shapeOf(context.corners(12), side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: .7),
              )),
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
                              border: Border(
                                right: BorderSide(
                                  color: scheme.outlineVariant.withValues(
                                    alpha: .5,
                                  ),
                                ),
                                bottom: BorderSide(
                                  color: scheme.outlineVariant.withValues(
                                    alpha: .5,
                                  ),
                                ),
                              ),
                            ),
                            padding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: cell,
                                    style: TextStyle(
                                      fontSize: context.text.label,
                                      fontWeight: r == 0
                                          ? context.weight(700)
                                          : context.weight(500),
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      hintText: r == 0 ? context.l10n.header : '—',
                                    ),
                                  ),
                                ),
                                if (r == 0 && cols > 1)
                                  InkWell(
                                    onTap: () => _removeColumn(c),
                                    child: Tooltip(
                                      message: context.l10n.removeColumn,
                                      child: Icon(
                                        AppIcons.close,
                                        size: context.iconSize(14),
                                        color: scheme.outline,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        SizedBox(
                          width: 36,
                          child: r == 0 || block.cells.length <= 2
                              ? null
                              : IconButton(
                                  tooltip: context.l10n.removeRow,
                                  visualDensity: VisualDensity.compact,
                                  iconSize: context.iconSize(16),
                                  onPressed: () => _removeRow(r),
                                  icon: Icon(
                                    AppIcons.circleMinus,
                                    color: scheme.outline,
                                  ),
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

/// A chart's points, each a label and a value, with the chart drawn below.
class ChartEditor extends StatelessWidget {
  const ChartEditor({super.key, required this.block, required this.onChanged});
  final DesignBlock block;
  final VoidCallback onChanged;

  void _add() {
    block.points.add((
      TextEditingController(text: appL10n.item(block.points.length + 1))
        ..addListener(onChanged),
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const dense = InputDecoration(isDense: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (label, value)) in block.points.indexed)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 6)),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: label,
                    decoration: dense.copyWith(labelText: context.l10n.label),
                  ),
                ),
                SizedBox(width: context.space(8)),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]')),
                    ],
                    decoration: dense.copyWith(
                      labelText: context.l10n.value,
                      errorText:
                          value.text.trim().isEmpty ||
                              num.tryParse(value.text.trim()) != null
                          ? null
                          : context.l10n.notANumber,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.removePoint,
                  visualDensity: VisualDensity.compact,
                  iconSize: context.iconSize(18),
                  onPressed: block.points.length <= 1 ? null : () => _remove(i),
                  icon: Icon(
                    AppIcons.circleMinus,
                    color: scheme.outline,
                  ),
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
        TextField(
          controller: block.url,
          autofocus: autofocus,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: Icon(block.kind.icon, size: context.iconSize(18)),
            labelText: '${block.kind.label} address',
            hintText: 'https://…',
            errorText: url.isEmpty || valid ? null : context.l10n.enterAFullWebAddress,
            suffixIcon: IconButton(
              tooltip: context.l10n.paste,
              icon: Icon(AppIcons.clipboardPaste, size: context.iconSize(18)),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text?.trim() ?? '';
                if (text.isNotEmpty) block.url.text = text;
              },
            ),
          ),
        ),
        SizedBox(height: context.space(8)),
        if (valid)
          RichPostContent(block.toMarkup())
        else
          Text(
            context.l10n.pasteAWebAddressOnPublish,
            style: TextStyle(
              fontSize: context.text.small,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// An info card: who or what it is about, and its look.
class CardEditor extends StatelessWidget {
  const CardEditor({super.key, 
    required this.block,
    required this.autofocus,
    required this.onChanged,
  });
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
          runSpacing: context.space(6),
          children: [
            for (final (kind, label, icon) in designCardKinds)
              ChoiceChip(
                avatar: Icon(icon, size: context.iconSize(16)),
                label: Text(context.l10n.data(label)),
                selected: block.cardKind == kind,
                showCheckmark: false,
                onSelected: (_) {
                  block.cardKind = kind;
                  onChanged();
                },
              ),
          ],
        ),
        SizedBox(height: context.space(8)),
        TextField(
          controller: block.target,
          autofocus: autofocus,
          decoration: InputDecoration(
            isDense: true,
            labelText: context.l10n.about2,
            hintText: hint,
          ),
        ),
        if (block.target.text.trim().isNotEmpty) ...[
          SizedBox(height: context.space(8)),
          RichPostContent(block.toMarkup()),
        ],
      ],
    );
  }
}
