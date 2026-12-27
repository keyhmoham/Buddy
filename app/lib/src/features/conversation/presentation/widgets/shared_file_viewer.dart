import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/file_ids.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../shared/files/file_types.dart';
import '../../../../shared/media/audio_bubble.dart';
import '../../../../shared/media/download_helper.dart';
import '../../../../shared/media/media_players.dart';
import '../../../computer/presentation/computer_view.dart' show computerSheetBreakpoint;
import '../../../desk/presentation/desk_controller.dart';
import '../../../files/presentation/file_viewer.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../data/providers.dart';

/// Opens a shared file (a video, a photo, a document) to play or read: as a
/// card window on the desk when a desk is on screen beside it (wide
/// screens), as the workspace's own files open; else in a bottom sheet.
Future<void> openSharedFile(
  BuildContext context, {
  required UploadedFile file,
  required String url,
  required Map<String, String> headers,
  Future<Uint8List> Function(UploadedFile file)? download,
}) async {
  final desk = DeskScope.maybeOf(context);
  final id = file.id.isNotEmpty ? file.id : sharedFileIdOf(url);
  if (desk != null &&
      RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(id) &&
      MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    await desk.openSharedFile(
      id,
      title: file.name,
      // A video is wide; a page of a document is tall, as workspace
      // files open.
      size: file.isVideo ? null : const Size(680, 620),
    );
    return;
  }
  final viewer = Builder(
    builder: (sheet) => SharedFileViewer(
      file: file,
      url: url,
      headers: headers,
      download: download,
      onClose: () => Navigator.of(sheet).pop(),
    ),
  );
  // Wide screen without a desk: a docked panel, never a bottom sheet.
  if (MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    await showFloatingPanel(context, viewer, maxWidth: 760);
    return;
  }
  await showAppSheet<void>(context, viewer, heightFactor: .94);
}

/// A file shared in a chat or a post, shown as what it is: a video or audio
/// player, an image, or a card to download it.
class SharedFileViewer extends StatelessWidget {
  const SharedFileViewer({
    super.key,
    required this.file,
    required this.url,
    required this.headers,
    this.download,
    this.showHeader = true,
    this.onClose,
  });

  final UploadedFile file;
  final String url;
  final Map<String, String> headers;
  final Future<Uint8List> Function(UploadedFile file)? download;

  /// A card window has its own title bar; the header is left out there.
  final bool showHeader;
  final VoidCallback? onClose;

  Future<void> _save(BuildContext context) async {
    final get = download;
    if (get == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final saved = await saveBytes(file.name, await get(file));
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            saved.isEmpty
                ? context.l10n.downloaded(file.name)
                : context.l10n.downloaded2(file.name, saved),
          ),
        ),
      );
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(context.l10n.downloadFailed(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final get = download;
    // Documents, books, PDFs, sheets, slides, code: the workspace's own
    // viewer, reading the shared file's bytes.
    if (!file.isVideo &&
        !file.isImage &&
        !file.isPlayableAudio &&
        get != null) {
      return Material(
        color: context.surfaceColor(SurfaceRole.page),
        child: WorkspaceFileViewer(
          key: ValueKey('shared-${file.id}-$url'),
          path: file.name.isEmpty ? 'file' : file.name,
          read: () => get(file),
          showHeader: showHeader,
          onClose: onClose,
          actions: [
            IconButton(
              tooltip: context.l10n.download,
              visualDensity: VisualDensity.compact,
              onPressed: () => _save(context),
              icon: Icon(AppIcons.download, size: context.iconSize(19)),
            ),
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final type = FileType.of(file.name);
    final name = file.name.isEmpty
        ? file.isVideo
              ? context.l10n.video
              : context.l10n.file
        : file.name;
    return Material(
      color: context.surfaceColor(SurfaceRole.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader)
            Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 6)),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: ShapeDecoration(
                      color: type.color.withValues(alpha: .16),
                      shape: context.style.shapeOf(context.corners(12)),
                    ),
                    child: Icon(
                      file.isVideo
                          ? AppIcons.clapperboard
                          : file.isPlayableAudio
                          ? AppIcons.audioLines
                          : type.icon,
                      size: context.iconSize(19),
                      color: type.color,
                    ),
                  ),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.body,
                            fontWeight: context.weight(700),
                          ),
                        ),
                        if (file.size > 0)
                          Text(
                            file.humanSize,
                            style: TextStyle(
                              fontSize: context.text.small,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (download != null)
                    IconButton(
                      tooltip: context.l10n.download,
                      onPressed: () => _save(context),
                      icon: Icon(AppIcons.download, size: context.iconSize(20)),
                    ),
                  if (onClose != null)
                    IconButton(
                      tooltip: context.l10n.close,
                      onPressed: onClose,
                      icon: const Icon(AppIcons.close),
                    ),
                ],
              ),
            ),
          Expanded(child: _body(context, scheme, name)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, ColorScheme scheme, String name) {
    if (file.isVideo) {
      return NetworkVideoPlayer(key: ValueKey(url), url: url, headers: headers);
    }
    if (file.isImage) {
      return ColoredBox(
        color: Colors.black,
        child: InteractiveViewer(
          maxScale: 6,
          child: Center(
            child: Image.network(
              url,
              headers: headers,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                AppIcons.imageOff,
                color: Colors.white54,
                size: context.iconSize(56),
              ),
            ),
          ),
        ),
      );
    }
    if (file.isPlayableAudio) {
      return Center(
        child: Container(
          margin: context.insets(const EdgeInsets.all(24)),
          padding: context.insets(const EdgeInsets.fromLTRB(20, 24, 20, 20)),
          decoration: context.surfaceDecoration(
            SurfaceRole.card,
            borderRadius: context.corners(AppShape.inner),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                file.isVoice ? AppIcons.mic : AppIcons.music,
                color: scheme.primary,
                size: context.iconSize(40),
              ),
              SizedBox(height: context.space(10)),
              Text(
                name,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: context.weight(700)),
              ),
              SizedBox(height: context.space(16)),
              AudioBubble(
                url: url,
                headers: headers,
                mime: file.mime,
                durationLabel: file.humanSize,
                voice: file.isVoice,
                seed: file.id.isEmpty ? url : file.id,
                width: 220,
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(FileType.of(file.name).icon, color: scheme.primary, size: context.iconSize(44)),
          SizedBox(height: context.space(10)),
          Text(name, style: TextStyle(fontWeight: context.weight(700))),
          SizedBox(height: context.space(4)),
          Text(
            [file.mime, file.humanSize].where((s) => s.isNotEmpty).join(' · '),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
          if (download != null) ...[
            SizedBox(height: context.space(16)),
            FilledButton.icon(
              onPressed: () => _save(context),
              icon: const Icon(AppIcons.download),
              label: Text(context.l10n.download),
            ),
          ],
        ],
      ),
    );
  }
}

/// A desk card window showing a shared file: it is looked up by its id and
/// shown with [SharedFileViewer].
class SharedFileWindow extends ConsumerStatefulWidget {
  const SharedFileWindow({
    super.key,
    required this.fileId,
  });
  final String fileId;

  @override
  ConsumerState<SharedFileWindow> createState() => _SharedFileWindowState();
}

class _SharedFileWindowState extends ConsumerState<SharedFileWindow> {
  late final Future<UploadedFile> _file = ref.read(buddyServiceProvider).fetchFile(
    widget.fileId,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<UploadedFile>(
    future: _file,
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(
          child: Padding(
            padding: context.insets(const EdgeInsets.all(24)),
            child: Text(
              context.l10n.thisFileIsNoLongerAvailable,
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      final file = snap.data;
      if (file == null) {
        return Padding(
          padding: context.insets(const EdgeInsets.all(24)),
          child: const SkeletonParagraph(lines: 8),
        );
      }
      return SharedFileViewer(
        file: file,
        url: ref.read(buddyServiceProvider).fileContentUrl(widget.fileId),
        headers: ref.read(buddyServiceProvider).authHeaders(),
        download: (f) => ref.read(buddyServiceProvider).downloadFile(widget.fileId),
        showHeader: false,
      );
    },
  );
}
