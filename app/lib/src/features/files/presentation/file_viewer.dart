import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/files/file_types.dart';
import '../../../shared/media/media_players.dart';
import '../data/workspace_files.dart';
import '../domain/documents.dart';
import 'code_view.dart';
import 'document_views.dart';
import 'file_actions.dart';
import 'file_views.dart';
import 'html_preview/html_preview.dart';
import '../../../design/theme/shapes.dart';

/// "1.4 MB".
String formatBytes(int bytes) {
  if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
  if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
  if (bytes >= 1 << 10) return '${(bytes / (1 << 10)).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// Opens a workspace file in a bottom sheet (phones).
Future<void> showWorkspaceFileSheet(
  BuildContext context, {
  required BuddyService service,
  required String spaceId,
  required String path,
}) => showAppSheet<void>(
  context,
  Builder(
    builder: (sheet) => WorkspaceFileViewer(
      service: service,
      spaceId: spaceId,
      path: path,
      onClose: () => Navigator.of(sheet).pop(),
    ),
  ),
  heightFactor: .94,
);

/// A file of the space's workspace, shown as what it is: highlighted code,
/// rendered Markdown, an image, a video or audio player, a PDF, a document,
/// a spreadsheet, slides, an archive's entries, a font, or bytes.
class WorkspaceFileViewer extends StatefulWidget {
  const WorkspaceFileViewer({
    super.key,
    this.service,
    this.spaceId = '',
    required this.path,
    this.showHeader = true,
    this.onClose,
    this.read,
    this.actions = const [],
  });

  /// Where a workspace file is read from and saved to (unused with [read]).
  final BuddyService? service;
  final String spaceId;

  /// The file's path, `/workspace/…`; with [read], its name.
  final String path;

  /// Reads a file that is not the workspace's (one shared in a chat): it is
  /// shown the same way, but not edited.
  final Future<Uint8List> Function()? read;

  /// More buttons for the header (Download, for a shared file).
  final List<Widget> actions;

  /// A card window has its own title bar; the header then only carries the
  /// file's actions.
  final bool showHeader;
  final VoidCallback? onClose;

  @override
  State<WorkspaceFileViewer> createState() => _WorkspaceFileViewerState();
}

class _WorkspaceFileViewerState extends State<WorkspaceFileViewer> {
  Uint8List? _bytes;
  Object? _error;
  bool _source = false;

  /// The text being edited, while it is.
  TextEditingController? _editor;
  bool _saving = false;

  bool get _dirty =>
      _editor != null && _bytes != null && _editor!.text != _text(_bytes!);

  @override
  void dispose() {
    _editor?.dispose();
    super.dispose();
  }

  void _edit(Uint8List bytes) => setState(() {
    _editor = TextEditingController(text: _text(bytes))
      ..addListener(() => setState(() {}));
  });

  Future<void> _stopEditing() async {
    if (_dirty) {
      final discard = await showAppDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.l10n.discardYourChanges),
          content: Text(context.l10n.hasChangesThatAreNotSaved(_name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(context.l10n.keepEditing),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(context.l10n.discard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    setState(() {
      _editor?.dispose();
      _editor = null;
    });
  }

  /// Saves the edited text. The computer is not woken for it.
  Future<void> _save() async {
    final editor = _editor;
    if (editor == null || !_dirty || _saving) return;
    setState(() => _saving = true);
    final bytes = Uint8List.fromList(utf8.encode(editor.text));
    final files = WorkspaceFiles(widget.service!, widget.spaceId);
    final saved = await runWorkspaceChange(
      context,
      ({required wake}) => files.write(widget.path, bytes, wake: wake),
      done: '$_name saved',
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _bytes = bytes;
    });
  }

  String get _name => widget.path.split('/').last;
  FileType get _type => FileType.of(_name);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant WorkspaceFileViewer old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || old.spaceId != widget.spaceId) _load();
  }

  Future<void> _load() async {
    setState(() {
      _bytes = null;
      _error = null;
      _editor?.dispose();
      _editor = null;
    });
    try {
      final read = widget.read;
      final bytes = read != null
          ? await read()
          : await WorkspaceFiles(
              widget.service!,
              widget.spaceId,
            ).read(widget.path);
      if (mounted) setState(() => _bytes = bytes);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Text files whose bytes are not text read as binary.
  static bool _looksBinary(Uint8List bytes) {
    final head = bytes.length > 8000 ? bytes.sublist(0, 8000) : bytes;
    return head.contains(0);
  }

  FileKind _kindOf(Uint8List bytes) {
    final kind = _type.kind;
    if ((kind == FileKind.code ||
            kind == FileKind.html ||
            kind == FileKind.text ||
            kind == FileKind.markdown) &&
        _looksBinary(bytes)) {
      return FileKind.binary;
    }
    return kind;
  }

  /// Kinds shown rendered, with their source a toggle away (HTML where a
  /// page can be rendered in the app; elsewhere its source).
  static Set<FileKind> get _renderable => {
    FileKind.markdown,
    FileKind.svg,
    if (htmlPreviewSupported) FileKind.html,
  };
  static const _textual = {
    FileKind.code,
    FileKind.html,
    FileKind.text,
    FileKind.markdown,
    FileKind.svg,
  };

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    final kind = bytes == null ? _type.kind : _kindOf(bytes);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          _header(context, bytes, kind),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          Expanded(
            child: _error != null
                ? FileMessage(
                    icon: AppIcons.circleAlert,
                    title: context.l10n.couldNotOpen3(_name),
                    detail: '$_error',
                    onRetry: _load,
                  )
                : bytes == null
                ? Padding(
                    padding: context.insets(const EdgeInsets.all(24)),
                    child: const SkeletonParagraph(lines: 10),
                  )
                : _editor != null
                ? CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.keyS,
                        control: true,
                      ): _save,
                      const SingleActivator(
                        LogicalKeyboardKey.keyS,
                        meta: true,
                      ): _save,
                    },
                    child: TextField(
                      controller: _editor,
                      autofocus: true,
                      expands: true,
                      maxLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: context.text.label,
                        height: 1.45,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: context.insets(const EdgeInsets.all(14)),
                      ),
                    ),
                  )
                : _body(context, bytes, kind),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, Uint8List? bytes, FileKind kind) {
    final scheme = Theme.of(context).colorScheme;
    final type = _type;
    return Padding(
      padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(
        widget.showHeader ? 14 : 10,
        widget.showHeader ? 10 : 4,
        6,
        4,
      )),
      child: Row(
        children: [
          if (widget.showHeader) ...[
            Container(
              width: 34,
              height: 34,
              decoration: ShapeDecoration(
                color: type.color.withValues(alpha: .16),
                shape: context.style.shapeOf(context.corners(12)),
              ),
              child: Icon(type.icon, size: context.iconSize(19), color: type.color),
            ),
            SizedBox(width: context.space(10)),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.showHeader)
                  Text(
                    _name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.body,
                      fontWeight: context.weight(700),
                    ),
                  ),
                Text(
                  [
                    // A shared file's name is its title already.
                    if (widget.read == null || !widget.showHeader) widget.path,
                    if (bytes != null) formatBytes(bytes.length),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.small,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (bytes != null && _editor != null) ...[
            Text(
              _saving
                  ? context.l10n.saving
                  : _dirty
                  ? context.l10n.unsaved
                  : context.l10n.saved,
              style: TextStyle(
                fontSize: context.text.small,
                color: _dirty ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            SizedBox(width: context.space(8)),
            FilledButton.tonal(
              onPressed: _dirty && !_saving ? _save : null,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: Text(context.l10n.save),
            ),
            IconButton(
              tooltip: context.l10n.stopEditing,
              visualDensity: VisualDensity.compact,
              onPressed: _stopEditing,
              icon: Icon(AppIcons.check, size: context.iconSize(19)),
            ),
          ] else ...[
            if (bytes != null &&
                widget.read == null &&
                _textual.contains(kind) &&
                kind != FileKind.svg)
              IconButton(
                tooltip: context.l10n.edit,
                visualDensity: VisualDensity.compact,
                onPressed: () => _edit(bytes),
                icon: Icon(AppIcons.pencil, size: context.iconSize(18)),
              ),
            if (bytes != null && _renderable.contains(kind))
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(
                    value: false,
                    tooltip: context.l10n.preview,
                    icon: Icon(AppIcons.eye, size: context.iconSize(16)),
                  ),
                  ButtonSegment(
                    value: true,
                    tooltip: context.l10n.source,
                    icon: Icon(AppIcons.code, size: context.iconSize(16)),
                  ),
                ],
                selected: {_source},
                onSelectionChanged: (v) => setState(() => _source = v.first),
              ),
            if (bytes != null && _textual.contains(kind))
              IconButton(
                tooltip: context.l10n.copy,
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _text(bytes)));
                  if (context.mounted) {
                    ScaffoldMessenger.maybeOf(
                      context,
                    )?.showSnackBar(SnackBar(content: Text(context.l10n.copied2(_name))));
                  }
                },
                icon: Icon(AppIcons.copy, size: context.iconSize(18)),
              ),
            IconButton(
              tooltip: context.l10n.reload,
              visualDensity: VisualDensity.compact,
              onPressed: _load,
              icon: Icon(AppIcons.refreshCw, size: context.iconSize(19)),
            ),
          ],
          ...widget.actions,
          if (widget.onClose != null)
            IconButton(
              tooltip: context.l10n.close,
              visualDensity: VisualDensity.compact,
              onPressed: widget.onClose,
              icon: Icon(AppIcons.close, size: context.iconSize(19)),
            ),
        ],
      ),
    );
  }

  static String _text(Uint8List bytes) =>
      utf8.decode(bytes, allowMalformed: true);

  Widget _body(BuildContext context, Uint8List bytes, FileKind kind) {
    try {
      return switch (kind) {
        FileKind.code => CodeView(
          source: _text(bytes),
          language: _type.language,
        ),
        FileKind.text => CodeView(source: _text(bytes)),
        FileKind.html =>
          _source || !htmlPreviewSupported
              ? CodeView(source: _text(bytes), language: 'xml')
              : htmlPreview(
                  key: ValueKey('html-${widget.path}-${bytes.length}'),
                  html: _text(bytes),
                ),
        FileKind.markdown =>
          _source
              ? CodeView(source: _text(bytes), language: 'markdown')
              : MarkdownPage(_text(bytes)),
        FileKind.svg =>
          _source
              ? CodeView(source: _text(bytes), language: 'xml')
              : Zoomable(
                  child: SvgPicture.memory(
                    bytes,
                    errorBuilder: (_, __, ___) =>
                        Text(context.l10n.thisPictureCouldNotBeDrawn),
                  ),
                ),
        FileKind.image => Zoomable(
          child: Image.memory(
            bytes,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => FileMessage(
              icon: AppIcons.imageOff,
              title: context.l10n.thisPictureCouldNotBeShown,
            ),
          ),
        ),
        FileKind.video => FileVideoPlayer(
          bytes: bytes,
          mime: FileType.mimeOf(_name),
        ),
        FileKind.audio => FileAudioPlayer(
          bytes: bytes,
          mime: FileType.mimeOf(_name),
          name: _name,
          color: _type.color,
        ),
        FileKind.pdf => PdfView(bytes: bytes, name: widget.path),
        FileKind.document => DocumentPageView(
          blocks: FileType.extensionOf(_name) == 'odt'
              ? readOdt(bytes)
              : readDocx(bytes),
        ),
        FileKind.spreadsheet => SpreadsheetView(
          sheets: switch (FileType.extensionOf(_name)) {
            'xlsx' => readXlsx(bytes),
            'ods' => readOds(bytes),
            final ext => [
              Sheet(_name, readDelimited(_text(bytes), tabs: ext == 'tsv')),
            ],
          },
        ),
        FileKind.presentation => SlidesView(
          slides: FileType.extensionOf(_name) == 'odp'
              ? readOdp(bytes)
              : readPptx(bytes),
        ),
        FileKind.archive => ArchiveListView(
          items: readArchive(bytes, _name),
          size: formatBytes,
        ),
        FileKind.font => FontPreview(bytes: bytes, name: _name),
        FileKind.binary => HexView(bytes),
      };
    } on DocumentUnreadable catch (e) {
      return FileMessage(
        icon: _type.icon,
        title: context.l10n.cannotShow(_name),
        detail: e.message,
      );
    } catch (_) {
      return HexView(bytes);
    }
  }
}

