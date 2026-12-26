import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/app_menu.dart';
import 'markup_block_editors.dart';
import 'markup_document.dart';
import 'markup_text_controller.dart';

/// One block of the designer: its kind, its own editor and its actions.
class BlockCard extends StatelessWidget {
  const BlockCard({
    super.key,
    required this.index,
    required this.block,
    required this.active,
    required this.first,
    required this.last,
    required this.autofocus,
    required this.onFocus,
    required this.onRemove,
    required this.onDuplicate,
    required this.onMove,
    required this.onChanged,
    required this.onConvert,
    this.hint,
  });
  final int index;
  final DesignBlock block;
  final bool active, first, last, autofocus;
  final String? hint;
  final ValueChanged<MarkupTextController?> onFocus;
  final VoidCallback onRemove, onDuplicate, onChanged;
  final ValueChanged<int> onMove;
  final ValueChanged<DesignKind> onConvert;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 8)),
      child: Focus(
        skipTraversal: true,
        canRequestFocus: false,
        onFocusChange: (has) {
          if (has) onFocus(null);
        },
        child: AnimatedContainer(
          duration: context.motion(160),
          decoration: BoxDecoration(
            color: context.surfaceColor(SurfaceRole.insetSoft),
            borderRadius: AppShape.borderRadius(context, 16),
            border: Border.all(
              color: active
                  ? scheme.primary.withValues(alpha: .7)
                  : scheme.outlineVariant.withValues(alpha: .45),
              width: active ? 1.5 : 1,
            ),
          ),
          padding: context.insets(const EdgeInsets.fromLTRB(6, 4, 6, 10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Padding(
                        padding: context.insets(const EdgeInsets.all(6)),
                        child: Icon(
                          AppIcons.gripVertical,
                          size: context.iconSize(18),
                          color: scheme.outline,
                        ),
                      ),
                    ),
                  ),
                  Icon(block.kind.icon, size: context.iconSize(16), color: scheme.primary),
                  SizedBox(width: context.space(6)),
                  Text(
                    block.kind.label,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(width: context.space(8)),
                  Expanded(child: _headerControls(context, scheme)),
                  _BlockMenu(
                    first: first,
                    last: last,
                    kind: block.kind,
                    onRemove: onRemove,
                    onDuplicate: onDuplicate,
                    onMove: onMove,
                    onConvert: onConvert,
                  ),
                ],
              ),
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(8, 2, 8, 0)),
                child: _editor(context, scheme),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Controls that belong in the block's header: a heading's level, a
  /// list's kind, a chart's type, a code block's language.
  Widget _headerControls(BuildContext context, ColorScheme scheme) {
    Widget chips<T>(
      List<(T, String)> options,
      T selected,
      ValueChanged<T> on,
    ) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        spacing: context.space(4),
        runSpacing: context.space(4),
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label, style: TextStyle(fontSize: context.text.small)),
              selected: value == selected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onSelected: (_) => on(value),
            ),
        ],
      ),
    );
    switch (block.kind) {
      case DesignKind.heading:
        return chips(
          [(1, 'H1'), (2, 'H2'), (3, 'H3')],
          block.level.clamp(1, 3),
          (v) {
            block.level = v;
            onChanged();
          },
        );
      case DesignKind.bullets:
      case DesignKind.numbers:
        return chips(
          [
            (DesignKind.bullets, '• Bullets'),
            (DesignKind.numbers, '1. Numbers'),
          ],
          block.kind,
          onConvert,
        );
      case DesignKind.chart:
        return chips([('bar', appL10n.data('Bars')), ('line', appL10n.data('Line'))], block.chartType, (v) {
          block.chartType = v;
          onChanged();
        });
      case DesignKind.code:
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: DropdownButton<String>(
            value: designCodeLanguages.contains(block.language)
                ? block.language
                : '',
            isDense: true,
            underline: const SizedBox.shrink(),
            borderRadius: AppShape.borderRadius(context, 12),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurface),
            items: [
              for (final l in designCodeLanguages)
                DropdownMenuItem(
                  value: l,
                  child: Text(l.isEmpty ? context.l10n.plainText : l),
                ),
            ],
            onChanged: (v) {
              block.language = v ?? '';
              onChanged();
            },
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _editor(BuildContext context, ColorScheme scheme) {
    InputDecoration plain(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
    );
    Widget text(
      MarkupTextController c, {
      required String hint,
      TextStyle? style,
      bool autofocus = false,
      int? maxLines,
      TextInputAction? action,
      ValueChanged<String>? onSubmitted,
    }) => Focus(
      onFocusChange: (has) {
        if (has) onFocus(c);
      },
      child: TextField(
        controller: c,
        autofocus: autofocus,
        minLines: 1,
        maxLines: maxLines,
        textInputAction: action,
        onSubmitted: onSubmitted,
        textCapitalization: TextCapitalization.sentences,
        style: style ?? TextStyle(fontSize: context.text.body, height: 1.45),
        decoration: plain(hint),
      ),
    );
    switch (block.kind) {
      case DesignKind.paragraph:
        return text(
          block.text,
          hint: hint ?? context.l10n.writeSomething,
          autofocus: autofocus,
        );
      case DesignKind.heading:
        return text(
          block.text,
          hint: context.l10n.heading,
          autofocus: autofocus,
          maxLines: 2,
          style: TextStyle(
            fontSize: switch (block.level) {
              1 => 22.0,
              2 => 19.0,
              _ => 16.5,
            },
            fontWeight: context.weight(700),
            height: 1.25,
          ),
        );
      case DesignKind.quote:
        return Container(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 12)),
          decoration: BoxDecoration(
            border: BorderDirectional(start: BorderSide(color: scheme.primary, width: 3)),
          ),
          child: text(
            block.text,
            hint: context.l10n.aQuoteWorthSharing,
            autofocus: autofocus,
            style: TextStyle(
              fontSize: context.text.body,
              height: 1.45,
              fontStyle: FontStyle.italic,
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      case DesignKind.bullets:
      case DesignKind.numbers:
        return _ListEditor(
          block: block,
          autofocus: autofocus,
          onFocus: onFocus,
          onChanged: onChanged,
          decoration: plain,
        );
      case DesignKind.code:
      case DesignKind.raw:
        return Container(
          decoration: BoxDecoration(
            color: context.surfaceColor(SurfaceRole.inset),
            borderRadius: context.corners(12),
          ),
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 10)),
          child: Focus(
            onFocusChange: (has) {
              if (has) onFocus(null);
            },
            child: TextField(
              controller: block.text,
              autofocus: autofocus,
              minLines: 3,
              maxLines: 14,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: context.text.label,
                height: 1.45,
              ),
              decoration: plain(
                block.kind == DesignKind.code
                    ? appL10n.data('// Paste or write code')
                    : context.l10n.markup,
              ),
            ),
          ),
        );
      case DesignKind.table:
        return TableEditor(block: block, onChanged: onChanged);
      case DesignKind.chart:
        return ChartEditor(block: block, onChanged: onChanged);
      case DesignKind.image:
      case DesignKind.video:
      case DesignKind.audio:
        return MediaEditor(block: block, autofocus: autofocus);
      case DesignKind.card:
        return CardEditor(
          block: block,
          autofocus: autofocus,
          onChanged: onChanged,
        );
      case DesignKind.divider:
        return Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
          child: Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: .8),
          ),
        );
    }
  }
}

class _BlockMenu extends StatelessWidget {
  const _BlockMenu({
    required this.first,
    required this.last,
    required this.kind,
    required this.onRemove,
    required this.onDuplicate,
    required this.onMove,
    required this.onConvert,
  });
  final bool first, last;
  final DesignKind kind;
  final VoidCallback onRemove, onDuplicate;
  final ValueChanged<int> onMove;
  final ValueChanged<DesignKind> onConvert;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback on, {
      bool enabled = true,
      Color? color,
    }) => PopupMenuItem(
      value: on,
      enabled: enabled,
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, size: context.iconSize(20), color: color),
        title: Text(label, style: TextStyle(color: color)),
      ),
    );
    final turnInto = [
      if (kind.isText || kind.isList)
        for (final k in [
          DesignKind.paragraph,
          DesignKind.heading,
          DesignKind.quote,
          DesignKind.bullets,
          DesignKind.numbers,
        ])
          if (k != kind) k,
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.l10n.removeBlock,
          visualDensity: VisualDensity.compact,
          iconSize: context.iconSize(18),
          onPressed: onRemove,
          icon: Icon(AppIcons.trash2, color: scheme.outline),
        ),
        AppPopupMenuButton<VoidCallback>(
          tooltip: context.l10n.blockActions,
          icon: Icon(AppIcons.more, size: context.iconSize(18), color: scheme.outline),
          onSelected: (on) => on(),
          itemBuilder: (_) => [
            item(
              AppIcons.arrowUp,
              context.l10n.moveUp,
              () => onMove(-1),
              enabled: !first,
            ),
            item(
              AppIcons.arrowDown,
              context.l10n.moveDown,
              () => onMove(1),
              enabled: !last,
            ),
            item(AppIcons.copy, context.l10n.duplicate, onDuplicate),
            if (turnInto.isNotEmpty) ...[
              const PopupMenuDivider(),
              for (final k in turnInto)
                item(
                  k.icon,
                  context.l10n.turnInto(k.label.toLowerCase()),
                  () => onConvert(k),
                ),
            ],
            const PopupMenuDivider(),
            item(
              AppIcons.trash2,
              context.l10n.remove,
              onRemove,
              color: scheme.error,
            ),
          ],
        ),
      ],
    );
  }
}

/// A list's items, each its own line with a bullet or number; Enter adds
/// the next item.
class _ListEditor extends StatefulWidget {
  const _ListEditor({
    required this.block,
    required this.autofocus,
    required this.onFocus,
    required this.onChanged,
    required this.decoration,
  });
  final DesignBlock block;
  final bool autofocus;
  final ValueChanged<MarkupTextController?> onFocus;
  final VoidCallback onChanged;
  final InputDecoration Function(String hint) decoration;

  @override
  State<_ListEditor> createState() => _ListEditorState();
}

class _ListEditorState extends State<_ListEditor> {
  final _nodes = <MarkupTextController, FocusNode>{};

  FocusNode _node(MarkupTextController c) => _nodes.putIfAbsent(c, () {
    final n = FocusNode();
    n.addListener(() {
      if (n.hasFocus) widget.onFocus(c);
    });
    return n;
  });

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _addAfter(int i) {
    final c = MarkupTextController();
    c.addListener(widget.onChanged);
    setState(() => widget.block.items.insert(i + 1, c));
    widget.onChanged();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _node(c).requestFocus(),
    );
  }

  void _remove(int i) {
    final items = widget.block.items;
    if (items.length == 1) {
      items.first.clear();
      return;
    }
    final c = items.removeAt(i);
    _nodes.remove(c)?.dispose();
    setState(() {});
    widget.onChanged();
    c.dispose();
    final next = items[(i - 1).clamp(0, items.length - 1)];
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _node(next).requestFocus(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = widget.block.items;
    final numbered = widget.block.kind == DesignKind.numbers;
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Row(
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  numbered ? '${i + 1}.' : '•',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.text.body,
                    fontWeight: context.weight(700),
                    color: scheme.primary,
                  ),
                ),
              ),
              Expanded(
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.backspace): () {
                      if (items[i].text.isEmpty) {
                        _remove(i);
                      } else {
                        // Not handled: let the field delete a character.
                        final c = items[i];
                        final sel = c.selection;
                        if (sel.isValid) {
                          final start = sel.isCollapsed
                              ? sel.start - 1
                              : sel.start;
                          if (start >= 0) {
                            c.value = TextEditingValue(
                              text:
                                  c.text.substring(0, start) +
                                  c.text.substring(sel.end),
                              selection: TextSelection.collapsed(offset: start),
                            );
                          }
                        }
                      }
                    },
                  },
                  child: TextField(
                    controller: items[i],
                    focusNode: _node(items[i]),
                    autofocus: widget.autofocus && i == 0,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _addAfter(i),
                    style: TextStyle(fontSize: context.text.body, height: 1.4),
                    decoration: widget.decoration(context.l10n.listItem),
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.removeItem,
                visualDensity: VisualDensity.compact,
                iconSize: context.iconSize(16),
                onPressed: () => _remove(i),
                icon: Icon(AppIcons.close, color: scheme.outline),
              ),
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _addAfter(items.length - 1),
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: Text(context.l10n.addItem),
          ),
        ),
      ],
    );
  }
}
