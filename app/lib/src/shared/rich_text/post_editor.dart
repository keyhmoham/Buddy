import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/text_direction.dart';
import '../../design/customization/app_style.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/action_list.dart';
import '../../design/widgets/app_text_field.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/overlay_panels.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/panel_header.dart';
import '../../design/widgets/segmented_tab_bar.dart';
import '../../design/widgets/sheet_body.dart';
import 'markup_bars.dart';
import 'markup_blocks.dart';
import 'markup_document.dart';
import 'markup_text_controller.dart';
import 'rich_post_content.dart';

/// The most a post's body may hold (the server's limit).
const postMaxLength = 4000;

/// Opens the visual post designer as a bottom sheet on mobile and a centered
/// modal on desktop. Returns the designed post as markdown (null if
/// cancelled). [initial] opens an existing post for editing.
Future<String?> showPostEditor(
  BuildContext context, {
  String? initial,
  String? hint,
  String title = 'Create a post',
  String publishLabel = 'Publish',
}) => showMarkupEditor(
  context,
  initial: initial,
  hint: hint,
  title: title,
  publishLabel: publishLabel,
  maxLength: postMaxLength,
);

/// Opens the visual message designer used in chats, so users can design rich
/// messages (headings, lists, tables, charts, media, cards) before sending.
Future<String?> showMessageDesigner(BuildContext context, {String? initial, String? hint}) => showMarkupEditor(
  context,
  initial: initial,
  hint: hint ?? context.l10n.writeYourMessage,
  title: context.l10n.designAMessage,
  publishLabel: context.l10n.sendToChat,
  publishIcon: AppIcons.send,
);

/// Opens the visual markup designer as a bottom sheet on mobile and a
/// centered modal on desktop. Every element of a post is a block with its
/// own controls; a Markdown tab stays for those who prefer writing it.
/// Returns the authored markdown (null if cancelled).
Future<String?> showMarkupEditor(
  BuildContext context, {
  String? initial,
  String? hint,
  String title = 'Create a post',
  String publishLabel = 'Publish',
  IconData publishIcon = AppIcons.upload,
  int? maxLength,
}) => showAdaptivePanel<String>(
  context,
  MarkupDesigner(
    initial: initial ?? '',
    hint: hint,
    title: title,
    publishLabel: publishLabel,
    publishIcon: publishIcon,
    maxLength: maxLength,
  ),
  breakpoint: Breakpoints.expanded,
  maxWidth: 1180,
  maxHeight: 860,
  heightFactor: .96,
);

enum _Mode { design, preview, markdown }

class MarkupDesigner extends StatefulWidget {
  const MarkupDesigner({
    super.key,
    required this.initial,
    this.hint,
    this.title = 'Create a post',
    this.publishLabel = 'Publish',
    this.publishIcon = AppIcons.upload,
    this.maxLength,
  });
  final String initial;
  final String? hint;
  final String title;
  final String publishLabel;
  final IconData publishIcon;
  final int? maxLength;

  @override
  State<MarkupDesigner> createState() => _MarkupDesignerState();
}

class _MarkupDesignerState extends State<MarkupDesigner> {
  late List<DesignBlock> _blocks;
  final _raw = TextEditingController();
  _Mode _mode = _Mode.design;

  /// The text field the formatting bar acts on, and its block.
  MarkupTextController? _activeText;
  DesignBlock? _activeBlock;

  /// The block whose first field takes the focus once it is built.
  Key? _focusOnBuild;

  @override
  void initState() {
    super.initState();
    _blocks = markupToDesign(widget.initial);
    if (_blocks.isEmpty) _blocks = [DesignBlock(DesignKind.paragraph)];
    _focusOnBuild = _blocks.first.key;
    _listen(_blocks);
  }

  @override
  void dispose() {
    for (final b in _blocks) {
      b.dispose();
    }
    _raw.dispose();
    super.dispose();
  }

  /// The controllers already rebuilding the designer.
  final _listened = <Listenable>{};

  void _listen(Iterable<DesignBlock> blocks) {
    // Rebuilt on every edit so the preview, counter and buttons follow.
    for (final b in blocks) {
      for (final l in [
        b.text,
        b.url,
        b.target,
        ...b.items,
        for (final row in b.cells) ...row,
        for (final (l, v) in b.points) ...[l, v],
      ]) {
        if (_listened.add(l)) l.addListener(_changed);
      }
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String get _markup => _mode == _Mode.markdown ? _raw.text.trim() : designToMarkup(_blocks);

  bool get _tooLong => widget.maxLength != null && _markup.length > widget.maxLength!;

  void _setMode(_Mode mode) {
    if (mode == _mode) return;
    setState(() {
      if (mode == _Mode.markdown) {
        _raw.text = designToMarkup(_blocks);
      } else if (_mode == _Mode.markdown) {
        for (final b in _blocks) {
          b.dispose();
        }
        _blocks = markupToDesign(_raw.text);
        if (_blocks.isEmpty) _blocks = [DesignBlock(DesignKind.paragraph)];
        _listen(_blocks);
        _activeText = null;
        _activeBlock = null;
      }
      _mode = mode;
    });
  }

  /// Adds a block of [kind] after the block being edited (or at the end).
  void _add(DesignKind kind) {
    final block = DesignBlock.empty(kind);
    _listen([block]);
    setState(() {
      final at = _activeBlock == null ? -1 : _blocks.indexOf(_activeBlock!);
      // An empty paragraph being edited is replaced rather than left behind.
      final active = at < 0 ? null : _activeBlock;
      if (active != null && active.kind == DesignKind.paragraph && active.isEmpty && kind != DesignKind.paragraph) {
        _blocks[at] = block;
        active.dispose();
      } else {
        _blocks.insert(at < 0 ? _blocks.length : at + 1, block);
      }
      _activeBlock = block;
      _activeText = block.kind.isText ? block.text : null;
      _focusOnBuild = block.key;
      if (_mode != _Mode.design) _mode = _Mode.design;
    });
  }

  void _remove(DesignBlock block) {
    setState(() {
      _blocks.remove(block);
      if (_activeBlock == block) {
        _activeBlock = null;
        _activeText = null;
      }
      if (_blocks.isEmpty) {
        final b = DesignBlock(DesignKind.paragraph);
        _listen([b]);
        _blocks.add(b);
      }
    });
    block.dispose();
  }

  void _duplicate(DesignBlock block) {
    final copy = block.duplicate();
    _listen([copy]);
    setState(() => _blocks.insert(_blocks.indexOf(block) + 1, copy));
  }

  void _move(DesignBlock block, int by) {
    final from = _blocks.indexOf(block);
    final to = (from + by).clamp(0, _blocks.length - 1);
    if (from == to) return;
    setState(() {
      _blocks.removeAt(from);
      _blocks.insert(to, block);
    });
  }

  /// Notes the block being edited and, when it is one, its formatted text
  /// field ([text] is null for a block's other fields).
  void _focus(DesignBlock block, MarkupTextController? text) {
    final next = text ?? (_activeBlock == block ? _activeText : null);
    if (_activeBlock == block && _activeText == next) return;
    setState(() {
      _activeBlock = block;
      _activeText = next;
    });
  }

  void _publish() {
    final md = _markup;
    if (md.isEmpty || _tooLong) return;
    Navigator.pop(context, md);
  }

  Future<void> _insertLink() async {
    final target = _activeText;
    if (target == null) return;
    final link = await askForLink(context, label: target.selectedText);
    if (link == null) return;
    final (label, url) = link;
    target.insert('[${label.isEmpty ? url : label}]($url)');
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 980, narrow = box.maxWidth < 520;
      final mode = wide && _mode == _Mode.preview ? _Mode.design : _mode;
      final gap = SizedBox(height: context.space(12));
      final formats = mode == _Mode.design && _activeText != null
          ? FormatBar(controller: _activeText!, onLink: _insertLink)
          : null;
      final editor = switch (mode) {
        _Mode.markdown => _markdownEditor(),
        _Mode.preview => _Preview(markup: _markup),
        _Mode.design => _designer(narrow),
      };
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => _activeText?.toggleWrap('**', '**'),
          const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () => _activeText?.toggleWrap('**', '**'),
          const SingleActivator(LogicalKeyboardKey.keyI, control: true): () => _activeText?.toggleWrap('*', '*'),
          const SingleActivator(LogicalKeyboardKey.keyI, meta: true): () => _activeText?.toggleWrap('*', '*'),
          const SingleActivator(LogicalKeyboardKey.enter, control: true): _publish,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): _publish,
        },
        child: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 12)),
          child: SheetBody(
            top: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelHeader(title: context.l10n.data(widget.title), onClose: () => Navigator.pop(context)),
                SizedBox(height: context.space(8)),
                _modes(mode, wide),
                gap,
                if (!narrow && mode == _Mode.design) ...[
                  Palette(onAdd: _add),
                  if (formats != null) ...[SizedBox(height: context.space(4)), formats],
                  gap,
                ],
              ],
            ),
            body: wide && mode == _Mode.design
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 6, child: editor),
                      SizedBox(width: context.space(16)),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.l10n.livePreview, style: SectionTitle.styleOf(context)),
                            SizedBox(height: context.space(6)),
                            Expanded(child: _Preview(markup: _markup)),
                          ],
                        ),
                      ),
                    ],
                  )
                : editor,
            bottom: Padding(
              padding: context.insets(const EdgeInsets.only(top: 8)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // On a phone, above the keyboard and under the thumb.
                  if (narrow && formats != null) ...[formats, SizedBox(height: context.space(4))],
                  _footer(narrow),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// Designing, how it will look, and the same thing as text. A wide editor
  /// shows the look beside the design and needs no tab for it.
  Widget _modes(_Mode selected, bool wide) {
    final l = context.l10n;
    final modes = [(_Mode.design, l.design), if (!wide) (_Mode.preview, l.preview), (_Mode.markdown, l.markdown)];
    return SegmentedTabBar(
      key: ValueKey(modes.length),
      labels: [for (final (_, label) in modes) label],
      selectedIndex: modes.indexWhere((m) => m.$1 == selected),
      onTap: (i) => _setMode(modes[i].$1),
    );
  }

  Future<void> _pickBlock() async {
    final kind = await showActions(context, title: context.l10n.addABlock, [
      for (final k in Palette.kinds) (value: k, icon: k.icon, label: k.label, danger: false),
    ]);
    if (kind != null && mounted) _add(kind);
  }

  Widget _designer(bool narrow) => ReorderableListView.builder(
    buildDefaultDragHandles: false,
    padding: context.insets(const EdgeInsets.only(bottom: 12)),
    itemCount: _blocks.length,
    footer: narrow
        ? WideButton(label: context.l10n.addABlock, icon: AppIcons.plus, quiet: true, onPressed: _pickBlock)
        : null,
    onReorder: (from, to) => setState(() {
      final b = _blocks.removeAt(from);
      _blocks.insert(to > from ? to - 1 : to, b);
    }),
    proxyDecorator: (child, _, animation) => Material(
      color: Colors.transparent,
      elevation: 6,
      shape: context.style.shapeOf(context.corners(16)),
      child: child,
    ),
    itemBuilder: (context, i) {
      final b = _blocks[i];
      final focus = _focusOnBuild == b.key;
      if (focus) _focusOnBuild = null;
      return BlockCard(
        key: b.key,
        index: i,
        block: b,
        active: _activeBlock == b,
        first: i == 0,
        last: i == _blocks.length - 1,
        autofocus: focus,
        hint: i == 0 ? widget.hint : null,
        onFocus: (text) => _focus(b, text),
        onRemove: () => _remove(b),
        onDuplicate: () => _duplicate(b),
        onMove: (by) => _move(b, by),
        onChanged: () => setState(() {}),
        onConvert: (to) => setState(() {
          b.convert(to);
          _listen([b]);
        }),
      );
    },
  );

  Widget _markdownEditor() => TextField(
    controller: _raw,
    expands: true,
    maxLines: null,
    minLines: null,
    onChanged: (_) => setState(() {}),
    textAlignVertical: TextAlignVertical.top,
    textDirection: _raw.text.isEmpty ? null : textDirectionOf(_raw.text),
    style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label, height: 1.5),
    decoration: InputDecoration(
      hintText: context.l10n.markdownForThoseWhoPreferWriting,
      helperText: context.l10n.switchBackToDesignToEdit,
      helperMaxLines: 2,
      fillColor: AppTextField.fillOf(context),
    ),
  );

  Widget _footer(bool narrow) {
    final length = _markup.length, max = widget.maxLength;
    final publish = length == 0 || _tooLong ? null : _publish;
    final label = context.l10n.data(widget.publishLabel);
    // The count is of use near the end of the room only.
    final count = max == null || length < max * .8
        ? null
        : Text(
            _tooLong ? context.l10n.overTheLimit(length - max) : localDigits(context, '$length / $max'),
            style: TextStyle(
              fontSize: context.text.small,
              color: _tooLong ? Theme.of(context).colorScheme.error : context.palette.muted,
            ),
          );
    if (narrow) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (count != null) ...[Center(child: count), SizedBox(height: context.space(6))],
          WideButton(label: label, icon: widget.publishIcon, onPressed: publish),
        ],
      );
    }
    return Row(
      children: [
        ?count,
        const Spacer(),
        FilledButton.icon(
          onPressed: publish,
          icon: Icon(widget.publishIcon, size: context.iconSize(18)),
          label: Text(label),
        ),
      ],
    );
  }
}

/// The post as it will look.
class _Preview extends StatelessWidget {
  const _Preview({required this.markup});
  final String markup;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: markup.isEmpty
        ? NothingHere(
            icon: AppIcons.eye,
            title: context.l10n.nothingToShow,
            text: context.l10n.yourDesignShowsHereAsYou,
          )
        : GlassSurface(
            child: Container(
              width: double.infinity,
              padding: context.insets(const EdgeInsets.all(16)),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontSize: context.text.body, height: 1.45),
                child: RichPostContent(markup),
              ),
            ),
          ),
  );
}
