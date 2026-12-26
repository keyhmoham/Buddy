import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/app_dialog.dart';
import '../../design/widgets/overlay_panels.dart';
import '../../design/widgets/page_parts.dart';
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
Future<String?> showMessageDesigner(
  BuildContext context, {
  String? initial,
  String? hint,
}) => showMarkupEditor(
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

  String get _markup =>
      _mode == _Mode.markdown ? _raw.text.trim() : designToMarkup(_blocks);

  bool get _tooLong =>
      widget.maxLength != null && _markup.length > widget.maxLength!;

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
      if (active != null &&
          active.kind == DesignKind.paragraph &&
          active.isEmpty &&
          kind != DesignKind.paragraph) {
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
    final link = await showAppDialog<(String, String)>(
      context: context,
      builder: (_) => LinkDialog(label: target.selectedText),
    );
    if (link == null) return;
    final (label, url) = link;
    target.insert('[${label.isEmpty ? url : label}]($url)');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 980;
        final mode = wide && _mode == _Mode.preview ? _Mode.design : _mode;
        final editor = switch (mode) {
          _Mode.markdown => _markdownEditor(scheme),
          _Mode.preview => _Preview(markup: _markup),
          _Mode.design => _designer(scheme),
        };
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
                _activeText?.toggleWrap('**', '**'),
            const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
                _activeText?.toggleWrap('**', '**'),
            const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
                _activeText?.toggleWrap('*', '*'),
            const SingleActivator(LogicalKeyboardKey.keyI, meta: true): () =>
                _activeText?.toggleWrap('*', '*'),
            const SingleActivator(LogicalKeyboardKey.enter, control: true):
                _publish,
            const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                _publish,
          },
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 12)),
            child: Column(
              children: [
                _header(wide, box.maxWidth < 520),
                SizedBox(height: context.space(10)),
                if (mode != _Mode.preview) ...[
                  Palette(onAdd: _add),
                  SizedBox(height: context.space(8)),
                ],
                if (mode == _Mode.design)
                  AnimatedSwitcher(
                    duration: context.motion(150),
                    child: _activeText == null
                        ? const SizedBox(width: double.infinity)
                        : Container(
                            alignment: AlignmentDirectional.centerStart,
                            padding: context.insets(const EdgeInsets.only(bottom: 8)),
                            child: FormatBar(
                              controller: _activeText!,
                              onLink: _insertLink,
                            ),
                          ),
                  ),
                Expanded(
                  child: wide && mode != _Mode.markdown
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 6, child: editor),
                            SizedBox(width: context.space(14)),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: context.insetsDirectional(const EdgeInsetsDirectional.only(
                                      start: 4,
                                      bottom: 6,
                                    )),
                                    child: Text(
                                      context.l10n.livePreview,
                                      style: SectionTitle.styleOf(context),
                                    ),
                                  ),
                                  Expanded(child: _Preview(markup: _markup)),
                                ],
                              ),
                            ),
                          ],
                        )
                      : editor,
                ),
                SizedBox(height: context.space(10)),
                _footer(scheme, box.maxWidth < 520),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(bool wide, bool narrow) => Row(
    children: [
      if (!narrow) ...[
        Icon(AppIcons.layoutDashboard, size: context.iconSize(24)),
        SizedBox(width: context.space(10)),
      ],
      Expanded(
        child: Text(
          context.l10n.data(widget.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
        ),
      ),
      SegmentedButton<_Mode>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: _Mode.design,
            icon: Icon(AppIcons.layoutDashboard, size: context.iconSize(17)),
            tooltip: context.l10n.design,
            label: narrow ? null : Text(context.l10n.design),
          ),
          if (!wide)
            ButtonSegment(
              value: _Mode.preview,
              icon: Icon(AppIcons.eye, size: context.iconSize(17)),
              tooltip: context.l10n.preview,
              label: narrow ? null : Text(context.l10n.preview),
            ),
          ButtonSegment(
            value: _Mode.markdown,
            icon: Icon(AppIcons.code, size: context.iconSize(17)),
            tooltip: context.l10n.markdown,
            label: wide ? Text(context.l10n.markdown) : null,
          ),
        ],
        selected: {wide && _mode == _Mode.preview ? _Mode.design : _mode},
        onSelectionChanged: (s) => _setMode(s.first),
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      SizedBox(width: context.space(4)),
      IconButton(
        tooltip: context.l10n.close,
        onPressed: () => Navigator.pop(context),
        icon: const Icon(AppIcons.close),
      ),
    ],
  );

  Widget _designer(ColorScheme scheme) => ReorderableListView.builder(
    buildDefaultDragHandles: false,
    padding: context.insets(const EdgeInsets.only(bottom: 12)),
    itemCount: _blocks.length,
    onReorder: (from, to) => setState(() {
      final b = _blocks.removeAt(from);
      _blocks.insert(to > from ? to - 1 : to, b);
    }),
    proxyDecorator: (child, _, animation) => Material(
      color: Colors.transparent,
      elevation: 6,
      borderRadius: AppShape.borderRadius(context, 16),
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

  Widget _markdownEditor(ColorScheme scheme) => TextField(
    controller: _raw,
    expands: true,
    maxLines: null,
    minLines: null,
    onChanged: (_) => setState(() {}),
    textAlignVertical: TextAlignVertical.top,
    style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label, height: 1.5),
    decoration: InputDecoration(
      hintText: context.l10n.markdownForThoseWhoPreferWriting,
      helperText:
          context.l10n.switchBackToDesignToEdit,
      filled: true,
      fillColor: context.surfaceColor(SurfaceRole.inset),
    ),
  );

  Widget _footer(ColorScheme scheme, bool narrow) {
    final length = _markup.length;
    final max = widget.maxLength;
    final empty = _markup.isEmpty;
    return Row(
      children: [
        if (max != null) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              value: (length / max).clamp(0, 1).toDouble(),
              strokeWidth: 2.5,
              backgroundColor: context.surfaceColor(SurfaceRole.inset),
              color: _tooLong
                  ? scheme.error
                  : length > max * .9
                  ? AppColors.warningOf(context)
                  : scheme.primary,
            ),
          ),
          SizedBox(width: context.space(8)),
          Text(
            _tooLong ? context.l10n.overTheLimit(length - max) : '$length / $max',
            style: TextStyle(
              fontSize: context.text.small,
              color: _tooLong ? scheme.error : scheme.onSurfaceVariant,
            ),
          ),
        ] else
          Text(
            '${_blocks.where((b) => !b.isEmpty).length} blocks',
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        const Spacer(),
        // On a phone the header's close button cancels.
        if (!narrow) ...[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          SizedBox(width: context.space(8)),
        ],
        FilledButton.icon(
          onPressed: empty || _tooLong ? null : _publish,
          icon: Icon(widget.publishIcon, size: context.iconSize(18)),
          label: Text(context.l10n.data(widget.publishLabel)),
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: context.surfaceDecoration(
        SurfaceRole.inset,
        borderRadius: AppShape.borderRadius(context, 16),
      ),
      child: markup.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AppIcons.eye,
                    size: context.iconSize(28),
                    color: scheme.onSurfaceVariant,
                  ),
                  SizedBox(height: context.space(6)),
                  Text(
                    context.l10n.yourDesignShowsHereAsYou,
                    style: TextStyle(
                      fontSize: context.text.small,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: context.insets(const EdgeInsets.all(16)),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontSize: context.text.body, height: 1.45),
                child: RichPostContent(markup),
              ),
            ),
    );
  }
}

