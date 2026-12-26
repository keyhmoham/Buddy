import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/media/media_preview_screen.dart';
import '../../../shared/media/play_badge.dart';
import '../../../shared/widgets/network_content_image.dart';
import '../../conversation/presentation/widgets/shared_file_viewer.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../design/theme/shapes.dart';

/// A post's images, GIFs and videos: one fills the width, more sit in a
/// two-column grid (at most four shown, the rest counted on the last tile).
/// Tapping one opens it full screen, where videos play.
class PostMediaGrid extends StatelessWidget {
  const PostMediaGrid({
    super.key,
    required this.media,
    required this.resolveUrl,
    required this.headers,
    required this.download,
  });

  final List<UploadedFile> media;

  /// The absolute streamable URL of a file (service.fileContentUrl).
  final String Function(UploadedFile file) resolveUrl;
  final Map<String, String> headers;

  /// A file's bytes, for the full-screen view's Download.
  final Future<Uint8List> Function(UploadedFile file) download;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final files =
        media.where((f) => f.isImage || f.isVideo).toList(growable: false);
    if (files.isEmpty) return const SizedBox.shrink();
    final shown = files.take(_shown).toList();
    final more = files.length - shown.length;
    final radius = BorderRadius.circular(AppShape.innerOf(context));
    if (shown.length == 1) {
      return CornerClip(
        corners: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: AspectRatio(
              aspectRatio: 16 / 10, child: _tile(context, files, 0, 0)),
        ),
      );
    }
    return CornerClip(
      corners: radius,
      child: GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: shown.length == 2 ? 1 : 16 / 10,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < shown.length; i++)
            _tile(context, files, i, i == shown.length - 1 ? more : 0),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, List<UploadedFile> files, int i, int more) {
    final file = files[i];
    final scheme = Theme.of(context).colorScheme;
    final url = resolveUrl(file);
    final Widget content = file.isImage
        ? NetworkContentImage(
            url: url,
            headers: headers,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => ColoredBox(
                color: context.surfaceColor(SurfaceRole.inset),
                child: Icon(AppIcons.imageOff,
                    color: scheme.onSurfaceVariant)))
        : const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [Color(0xFF2A2340), Color(0xFF0E0C16)])),
            child: Center(child: PlayBadge(size: 58)));
    return Semantics(
      button: true,
      label: file.isVideo ? context.l10n.playVideo : context.l10n.openImage,
      child: InkWell(
        // A video plays in the player (a desk window or a sheet); an
        // image opens full screen.
        onTap: () => file.isVideo
            ? openSharedFile(context,
                file: file, url: url, headers: headers, download: download)
            : Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => MediaPreviewScreen(
                    file: file,
                    headers: headers,
                    url: url,
                    onDownload: download))),
        child: Stack(fit: StackFit.expand, children: [
          content,
          if (file.isGif)
            const Positioned(left: 8, bottom: 8, child: _Label('GIF')),
          if (more > 0)
            ColoredBox(
                color: Colors.black54,
                child: Center(
                    child: Text('+$more',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: context.text.heading,
                            fontWeight: context.weight(700))))),
        ]),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: ShapeDecoration(
          color: Colors.black54, shape: context.style.shapeOf(context.corners(6))),
      child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
          child: Text(text,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: context.text.small,
                  fontWeight: context.weight(700)))));
}
