import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/customization/props/shape_props.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/app_chip.dart';
import '../../design/widgets/app_menu.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/settings_kit.dart';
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
    final p = context.palette;
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 8)),
      child: Focus(
        skipTraversal: true,
        canRequestFocus: false,
        onFocusChange: (has) {
          if (has) onFocus(null);
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: context.style.shape(
              context.style(ShapeProps.card),
              side: active ? BorderSide(color: p.accent, width: 1.5) : BorderSide.none,
            ),
          ),
          child: GlassSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ReorderableDragStartListener(
                      index: index,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: SizedBox(
                          width: 36,
                          height: 44,
                          child: Icon(AppIcons.gripVertical, size: context.iconSize(18), color: p.muted),
                        ),
                      ),
                    ),
                    Text(
                      block.kind.label,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(600),
                        color: p.secondary,
                      ),
                    ),
                    SizedBox(width: context.space(12)),
                    Expanded(child: _headerControls(context)),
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
                Padding(padding: context.insets(const EdgeInsets.fromLTRB(12, 0, 12, 12)), child: _editor(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Controls that belong in the block's header: a heading's level, a
  /// chart's type, a code block's language.
  Widget _headerControls(BuildContext context) {
    Widget chips<T>(List<(T, String)> options, T selected, ValueChanged<T> on) => Wrap(
      spacing: context.space(6),
      children: [
        for (final (value, label) in options)
          AppChip(label: label, selected: value == selected, onTap: () => on(value)),
      ],
    );
    switch (block.kind) {
      case DesignKind.heading:
        return chips([(1, 'H1'), (2, 'H2'), (3, 'H3')], block.level.clamp(1, 3), (v) {
          block.level = v;
          onChanged();
        });
      case DesignKind.chart:
        return chips([('bar', appL10n.data('Bars')), ('line', appL10n.data('Line'))], block.chartType, (v) {
          block.chartType = v;
          onChanged();
        });
      case DesignKind.code:
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Builder(
            builder: (context) => AppChip(
              label: block.language.isEmpty ? context.l10n.plainText : block.language,
              icon: AppIcons.chevronsUpDown,
              onTap: () => _pickLanguage(context),
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final language = await showSettingsChoice(
      context,
      title: context.l10n.languageTitle,
      value: block.language,
      choices: [for (final l in designCodeLanguages) AppChoice(l, l.isEmpty ? context.l10n.plainText : l)],
    );
    if (language == null) return;
    block.language = language;
    onChanged();
  }

  Widget _editor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
        return text(block.text, hint: hint ?? context.l10n.writeSomething, autofocus: autofocus);
      case DesignKind.heading:
        return text(
          block.text,
          hint: context.l10n.heading,
          autofocus: autofocus,
          maxLines: 2,
          style: TextStyle(
            fontSize: switch (block.level) {
              1 => context.text.title,
              2 => context.text.heading,
              _ => context.text.body,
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
          decoration: ShapeDecoration(
            color: context.surfaceColor(SurfaceRole.inset),
            shape: context.style.shapeOf(context.corners(12)),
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
              style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label, height: 1.45),
              decoration: plain(
                block.kind == DesignKind.code ? appL10n.data('// Paste or write code') : context.l10n.customMarkup,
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
        return CardEditor(block: block, autofocus: autofocus, onChanged: onChanged);
      case DesignKind.divider:
        return Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
          child: const RowLine(inset: 0),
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
    final l = context.l10n;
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
    return AppPopupMenuButton<VoidCallback>(
      tooltip: l.blockActions,
      icon: Icon(AppIcons.more, size: context.iconSize(18), color: context.palette.muted),
      onSelected: (on) => on(),
      itemBuilder: (_) => [
        if (!first) menuItem(() => onMove(-1), AppIcons.arrowUp, l.moveUp),
        if (!last) menuItem(() => onMove(1), AppIcons.arrowDown, l.moveDown),
        menuItem(onDuplicate, AppIcons.copy, l.duplicate),
        for (final k in turnInto) menuItem(() => onConvert(k), k.icon, l.turnInto(k.label.toLowerCase())),
        menuItem(onRemove, AppIcons.trash2, l.remove, danger: true),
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _node(c).requestFocus());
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _node(next).requestFocus());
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
                  style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700), color: scheme.primary),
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
                          final start = sel.isCollapsed ? sel.start - 1 : sel.start;
                          if (start >= 0) {
                            c.value = TextEditingValue(
                              text: c.text.substring(0, start) + c.text.substring(sel.end),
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
              RoundAction(
                icon: AppIcons.close,
                tooltip: context.l10n.removeItem,
                iconSize: 16,
                onPressed: () => _remove(i),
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
