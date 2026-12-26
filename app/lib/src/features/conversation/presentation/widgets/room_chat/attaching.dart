part of '../room_chat.dart';

List<XTypeGroup> get _imageTypes => [
  XTypeGroup(
    label: appL10n.data('Images'),
    mimeTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
    extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
  ),
];

List<XTypeGroup> get _videoTypes => [
  XTypeGroup(
    label: appL10n.data('Videos'),
    mimeTypes: [
      'video/mp4',
      'video/quicktime',
      'video/webm',
      'video/ogg',
      'video/x-msvideo',
    ],
    extensions: ['mp4', 'mov', 'webm', 'ogv', 'avi', 'mkv'],
  ),
];

List<XTypeGroup> get _audioTypes => [
  XTypeGroup(
    label: appL10n.data('Audio'),
    mimeTypes: [
      'audio/mpeg',
      'audio/mp4',
      'audio/wav',
      'audio/x-wav',
      'audio/ogg',
      'audio/webm',
      'audio/aac',
      'audio/x-m4a',
      'audio/opus',
      'audio/amr',
    ],
    extensions: [
      'mp3',
      'm4a',
      'wav',
      'ogg',
      'oga',
      'opus',
      'webm',
      'aac',
      'amr',
    ],
  ),
];

List<XTypeGroup> get _documentTypes => [
  XTypeGroup(
    label: appL10n.data('Documents'),
    mimeTypes: [
      'application/pdf',
      'text/plain',
      'text/csv',
      'text/markdown',
      'application/json',
      'application/zip',
      'application/msword',
      'text/html',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    ],
    extensions: [
      'pdf',
      'txt',
      'md',
      'csv',
      'json',
      'log',
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'zip',
      'rar',
      '7z',
      'tar',
      'gz',
      'yaml',
      'yml',
      'html',
      'htm',
    ],
  ),
];

/// Files, folders and media put on a message.
mixin _RoomChatAttaching on _RoomChatBase {
  @override
  void _showAttachSheet([BuildContext? anchor]) {
    showAppPicker<void>(
      context: context,
      anchor: anchor,
      builder: (context) {
        void close(VoidCallback go) {
          Navigator.pop(context);
          go();
        }

        final tiles = <Widget>[
          if (_actions?.canAttach ?? true) ...[
            _attachOption(context, AppIcons.image, context.l10n.photoGif, () => close(() => _pickFile(_imageTypes))),
            _attachOption(context, AppIcons.video, context.l10n.video, () => close(() => _pickFile(_videoTypes))),
            _attachOption(context, AppIcons.music, context.l10n.audioFile, () => close(() => _pickFile(_audioTypes))),
            _attachOption(context, AppIcons.file, context.l10n.document, () => close(() => _pickFile(_documentTypes))),
          ],
          if (widget.mentionable.isNotEmpty)
            _attachOption(context, AppIcons.at, context.l10n.mentionAnAgent, () {
              Navigator.pop(context);
              _pickMention(this.context);
            }),
          for (final o in widget.attachExtras) _attachOption(context, o.icon, o.label, () => close(o.onTap)),
          // A folder of a project computer, in the prompt's context; the agent works in it there.
          if (_actions?.canPickFolder ?? true) _attachOption(context, AppIcons.folderSymlink, context.l10n.projectFolder, () => close(_attachFolder)),
          if (_actions?.canDesign ?? true) _attachOption(context, AppIcons.spark, context.l10n.designAMessage, () => close(_openDesigner)),
        ];
        return SafeArea(
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 20)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetTitle(context.l10n.addToMessage),
                // The same size cells in rows of four (three on a narrow screen), so nothing sits alone or shifts.
                LayoutBuilder(builder: (context, box) {
                  final cols = box.maxWidth >= 300 ? 4 : 3;
                  const gap = 8.0;
                  final w = (box.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(spacing: gap, runSpacing: context.space(14), children: [for (final t in tiles) SizedBox(width: w, child: t)]);
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  /// One cell of the attach sheet: an icon in its tile with its name under it.
  Widget _attachOption(BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      customBorder: context.style.shapeOf(context.corners(16)),
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: ShapeDecoration(
                color: p.soft,
                shape: context.style.shapeOf(context.corners(AppShape.inner)),
              ),
              child: Icon(icon, color: p.onSoft, size: context.iconSize(22)),
            ),
            SizedBox(height: context.space(6)),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.text.label,
                fontWeight: context.weight(500),
                height: 1.4,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Direct chats always store attachments via `users.dm_file_upload` keyed by
  /// the peer account id — even after `ensureDirectSpace` binds a desk space.
  /// `spaces.message_send` for Directs still claims `direct_attachments`, so
  /// `spaces.file_upload` ids 400. Person↔person and person↔agent DMs both use
  /// this path.
  Future<void> _pickFile(List<XTypeGroup> types) async {
    final deps = widget.dependencies;
    // Person DMs: users.dm_file_upload (peer account id). Rooms: spaces.file_upload.
    if (deps == null || !(_actions?.canAttach ?? false)) return;
    final XFile? picked;
    try {
      picked = await openFile(acceptedTypeGroups: types);
    } catch (_) {
      return;
    }
    if (picked == null || !mounted) return;
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;
      final draft = DraftAttachment(
        name: picked.name,
        mime: mimeFromName(picked.name),
        bytes: bytes,
      );
      setState(() => _drafts.add(draft));
      await _uploadDraft(draft);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.readFailed(e))));
    }
  }

  Future<void> _attachFolder() async {
    final deps = widget.dependencies;
    if (deps == null) return;
    final folder = await attachProjectFolder(
      context,
      deps,
      initialSpace: widget.spaceId,
    );
    if (folder == null || !mounted) return;
    final ref = 'folder:${folder['id']}';
    if (_drafts.any((d) => d.fileId == ref)) return;
    setState(
      () => _drafts.add(
        DraftAttachment(
            name: '${folder['name']}',
            mime: 'inode/directory',
            bytes: Uint8List(0),
          )
          ..fileId = ref
          ..uploaded = true,
      ),
    );
  }

  @override
  Future<void> _uploadDraft(DraftAttachment draft) async {
    final api = _actions;
    if (api == null) return;
    setState(() => draft.uploading = true);
    try {
      final uploaded = await api.upload(
        name: draft.name,
        mime: draft.mime,
        bytes: draft.bytes,
        voice: draft.voice,
        durationMs: draft.durationMs,
        waveform: draft.waveform,
      );
      draft.file = uploaded;
      draft.fileId = uploaded.id;
      draft.uploaded = true;
    } catch (e) {
      draft.error = e.toString();
    } finally {
      // The upload finished (success or failure) — stop the spinner.
      draft.uploading = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _removeDraft(DraftAttachment draft) async {
    // Best-effort cleanup of the uploaded file so cancelled drafts don't leak
    // into the workspace file library.
    // An attached folder stays shared; only uploaded files are removed.
    if (draft.uploaded &&
        draft.fileId.isNotEmpty &&
        !draft.fileId.startsWith('folder:')) {
      try {
        final api = _actions;
        if (api != null && draft.file != null) await api.discard(draft.file!);
      } catch (_) {}
    }
    if (mounted) setState(() => _drafts.remove(draft));
  }

  @override
  Widget _draftChip(DraftAttachment d) {
    return Container(
      width: 160,
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
      decoration: ShapeDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        shape: context.style.shapeOf(context.corners(12)),
      ),
      child: Row(
        children: [
          if (d.bytes.isNotEmpty && d.mime.startsWith('image/'))
            CornerClip(
              corners: context.corners(6),
              child: Image.memory(
                d.bytes,
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            )
          else
            Icon(
              d.mime == 'inode/directory'
                  ? AppIcons.folderSymlink
                  : d.mime.startsWith('audio/')
                  ? AppIcons.mic
                  : d.mime.startsWith('video/')
                  ? AppIcons.video
                  : AppIcons.file,
              size: context.iconSize(22),
              color: AppColors.primaryOf(context),
            ),
          SizedBox(width: context.space(7)),
          Expanded(
            child: d.uploading
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : d.error != null
                ? Icon(
                    AppIcons.circleAlert,
                    color: AppColors.dangerOf(context),
                    size: context.iconSize(16),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.text.small,
                          fontWeight: context.weight(700),
                        ),
                      ),
                      Text(
                        context.l10n.readyToSend,
                        style: TextStyle(
                          fontSize: context.text.small,
                          color: AppColors.successOf(context),
                        ),
                      ),
                    ],
                  ),
          ),
          SizedBox(width: context.space(3)),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: context.iconSize(14),
            onPressed: () => _removeDraft(d),
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );
  }
}
