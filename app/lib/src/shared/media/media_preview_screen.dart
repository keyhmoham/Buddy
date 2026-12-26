import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/tokens/theme_surface.dart';
import '../../domain/models/uploaded_file.dart';
import '../widgets/network_content_image.dart';
import 'audio_bubble.dart';
import 'download_helper.dart';

/// Fullscreen preview of a shared file: images/gifs, video (with inline
/// playback), audio/voice (with playback) and documents (with download).
class MediaPreviewScreen extends StatefulWidget {
  const MediaPreviewScreen({
    super.key,
    required this.file,
    required this.headers,
    this.url,
    this.bytes,
    this.onDownload,
  });

  final UploadedFile file;
  final Map<String, String> headers;

  /// Absolute streamable URL for the file (see service.fileContentUrl).
  final String? url;
  final Uint8List? bytes;
  final Future<Uint8List> Function(UploadedFile file)? onDownload;

  @override
  State<MediaPreviewScreen> createState() => _MediaPreviewScreenState();
}

class _MediaPreviewScreenState extends State<MediaPreviewScreen> {
  VideoPlayerController? _video;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.file.isVideo) _initVideo();
  }

  String get _url => widget.url ?? widget.file.contentUrl;

  Future<void> _initVideo() async {
    try {
      final c = VideoPlayerController.networkUrl(
        Uri.parse(_url),
        httpHeaders: widget.headers,
      );
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _video = c);
    } catch (_) {
      if (mounted) setState(() => _videoFailed = true);
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final file = widget.file;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        toolbarHeight: kToolbarHeight,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (file.isImage || file.isVideo || file.isPlayableAudio)
            IconButton(
              tooltip: context.l10n.download,
              onPressed: () => _download(context),
              icon: const Icon(AppIcons.download),
            ),
        ],
      ),
      body: Center(
        child: _body(file, scheme),
      ),
    );
  }

  Widget _body(UploadedFile file, ColorScheme scheme) {
    if (file.isImage) {
      return GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          maxScale: 6,
          child: file.bytes != null
              ? Image.memory(file.bytes!)
              : NetworkContentImage(
                  url: _url,
                  headers: widget.headers,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(AppIcons.imageOff,
                      color: Colors.white54, size: context.iconSize(64))),
        ),
      );
    }
    if (file.isVideo) {
      final v = _video;
      if (_videoFailed || v == null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.video,
                color: Colors.white54, size: context.iconSize(64)),
            SizedBox(height: context.space(12)),
            Text('${file.name} · ${file.humanSize}',
                style: const TextStyle(color: Colors.white70)),
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio:
                v.value.aspectRatio <= 0 ? 16 / 9 : v.value.aspectRatio,
            child: VideoPlayer(v),
          ),
          SizedBox(height: context.space(12)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  v.value.isPlaying
                      ? AppIcons.circlePause
                      : AppIcons.circlePlay,
                  color: Colors.white,
                  size: context.iconSize(52),
                ),
                onPressed: () {
                  setState(() {
                    if (v.value.isPlaying) {
                      v.pause();
                    } else {
                      v.play();
                    }
                  });
                },
              ),
              SizedBox(width: context.space(12)),
              IconButton(
                icon: Icon(AppIcons.rotateCcw,
                    color: Colors.white, size: context.iconSize(34)),
                onPressed: () => v.seekTo(Duration.zero),
              ),
            ],
          ),
        ],
      );
    }
    if (file.isPlayableAudio) {
      return Container(
        margin: context.insets(const EdgeInsets.all(24)),
        padding: context.insets(const EdgeInsets.all(20)),
        decoration: context.surfaceDecoration(
          SurfaceRole.card,
          borderRadius: AppShape.borderRadius(context, 16),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(file.isVoice ? AppIcons.mic : AppIcons.music,
              color: AppColors.primaryOf(context), size: context.iconSize(40)),
          SizedBox(height: context.space(8)),
          Text(file.name, style: TextStyle(fontWeight: context.weight(700))),
          SizedBox(height: context.space(12)),
          AudioBubble(
            url: _url,
            headers: widget.headers,
            mime: file.mime,
            durationLabel: file.humanSize,
          ),
        ]),
      );
    }
    // Documents and other binary files: show a card + download.
    return Container(
      margin: context.insets(const EdgeInsets.all(24)),
      padding: context.insets(const EdgeInsets.all(20)),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: AppShape.borderRadius(context, 16),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(AppIcons.file,
            color: AppColors.primaryOf(context), size: context.iconSize(40)),
        SizedBox(height: context.space(8)),
        Text(file.name,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: context.weight(700))),
        SizedBox(height: context.space(4)),
        Text('${file.mime} · ${file.humanSize}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: context.text.small)),
        SizedBox(height: context.space(16)),
        FilledButton.icon(
          onPressed: () => _download(context),
          icon: const Icon(AppIcons.download),
          label: Text(context.l10n.download),
        ),
      ]),
    );
  }

  Future<void> _download(BuildContext context) async {
    final bytes = await (widget.onDownload ??
        (_) async {
          return widget.bytes ?? Uint8List(0);
        })(widget.file);
    if (!context.mounted) return;
    final saved = await saveBytes(widget.file.name, bytes);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(saved.isEmpty
            ? context.l10n.downloadedBrowser(widget.file.name)
            : context.l10n.downloaded2(widget.file.name, saved))));
  }
}
