import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../shared/media/audio_bubble.dart';
import '../../../../shared/media/download_helper.dart';
import '../../../../shared/media/media_preview_screen.dart';
import '../../../../shared/media/video_bubble.dart';
import '../../../../shared/widgets/network_content_image.dart';
import 'shared_file_viewer.dart';

/// Renders a single attached file inside a chat bubble, adapting to its type:
/// images/gifs inline preview, videos/audio inline players (with graceful
/// fallbacks), and documents as a card with a download action.
class AttachmentBubble extends StatelessWidget {
  const AttachmentBubble({
    super.key,
    required this.file,
    required this.headers,
    required this.fetchBytes,
    this.resolveUrl,
    this.mine = false,
    this.maxWidth = 240,
    this.compact = false,
    this.radius,
    this.overlay,
  });

  final UploadedFile file;
  final Map<String, String> headers;
  final Future<Uint8List> Function(UploadedFile file) fetchBytes;

  /// Resolves the file's relative content url into an absolute, streamable URL
  /// (the service also appends the auth token on web). Defaults to the raw
  /// backend value.
  final String Function(UploadedFile file)? resolveUrl;
  final bool mine;
  final double maxWidth;

  /// A chat message's photo, Telegram-style: in its own proportions (not a fixed crop), nothing under it, and [overlay] (the time
  /// and ticks) on the picture when it is the whole message.
  final bool compact;

  /// The corner of a picture or video; 0 where it fills a bubble's edge.
  final double? radius;
  final Widget? overlay;

  String get _url => resolveUrl?.call(file) ?? file.contentUrl;

  /// Whether the running platform can play network video via video_player.
  static bool get _videoSupported {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  /// Whether the running platform can play network audio via just_audio.
  static bool get _audioSupported {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (file.isFolder) {
      // A project folder attached to the prompt: it stays on that computer.
      return Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
        decoration: ShapeDecoration(
          color: context.surfaceColor(SurfaceRole.inset),
          shape: context.style.shapeOf(context.corners(12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.folderSymlink, color: scheme.primary),
            SizedBox(width: context.space(10)),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: context.weight(700)),
                  ),
                  if (file.detail.isNotEmpty)
                    Text(
                      file.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (file.isImage) {
      return _image(context);
    }
    if (file.isVideo) {
      if (_videoSupported) {
        return VideoBubble(
          url: _url,
          headers: headers,
          file: file,
          download: fetchBytes,
          mine: mine,
          width: maxWidth,
          radius: radius,
        );
      }
      return _fallbackMediaCard(context, AppIcons.video, context.l10n.video2(file.humanSize));
    }
    if (file.isPlayableAudio) {
      if (_audioSupported) {
        final player = AudioBubble(
          url: _url,
          headers: headers,
          mime: file.mime,
          durationLabel: file.durationMs > 0 ? _fmtMs(file.durationMs) : file.humanSize,
          mine: mine,
          voice: _voiceNote,
          seed: file.id.isEmpty ? _url : file.id,
          waveform: file.waveform.isEmpty ? null : file.waveform,
          width: (maxWidth - 60).clamp(120.0, 260.0),
        );
        // A voice note is just its player; a track also names itself.
        if (_voiceNote) return player;
        return _audioCard(context, player);
      }
      return _fallbackMediaCard(context, AppIcons.audioLines, context.l10n.audio(file.humanSize));
    }
    if (_isLink) return _link(context, scheme);
    // Documents and everything else.
    return _document(context, scheme);
  }

  /// A recording (voice_….webm, an ogg/opus note) rather than a track.
  bool get _voiceNote =>
      file.voice ||
      file.name.toLowerCase().contains('voice') ||
      const ['ogg', 'opus', 'amr', 'webm'].contains(file.extension);

  static String _fmtMs(int ms) => appDigits(_fmtMsText(ms));

  static String _fmtMsText(int ms) {
    final s = (ms / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// A saved web page or shortcut (.html, .url, .webloc).
  bool get _isLink =>
      file.mime.contains('html') ||
      file.mime.contains('url') ||
      const ['url', 'webloc', 'htm', 'html'].contains(file.extension);

  /// An audio track: its name over the player, on a card.
  Widget _audioCard(BuildContext context, Widget player) {
    final scheme = Theme.of(context).colorScheme;
    final fg = mine ? scheme.onPrimaryContainer : scheme.onSurface;
    return Container(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(10, 10, 12, 10)),
      decoration: ShapeDecoration(
        color: mine ? scheme.onPrimaryContainer.withValues(alpha: .08) : context.surfaceColor(SurfaceRole.inset),
        shape: context.style.shapeOf(context.corners(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.music, size: context.iconSize(14), color: fg),
              SizedBox(width: context.space(5)),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth - 40),
                child: Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700), color: fg),
                ),
              ),
            ],
          ),
          SizedBox(height: context.space(8)),
          player,
        ],
      ),
    );
  }

  /// A link: a page's globe, its name and where it opens.
  Widget _link(BuildContext context, ColorScheme scheme) {
    return Material(
      color: context.surfaceColor(SurfaceRole.inset),
      shape: context.style.shapeOf(context.corners(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: SizedBox(
          width: maxWidth.isFinite ? maxWidth : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [scheme.primary.withValues(alpha: .35), scheme.tertiary.withValues(alpha: .25)],
                  ),
                ),
                child: Icon(AppIcons.globe, size: context.iconSize(30), color: scheme.onPrimaryContainer),
              ),
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(12, 9, 12, 10)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.small),
                          ),
                          SizedBox(height: context.space(2)),
                          Text(
                            context.l10n.link(file.humanSize),
                            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Icon(AppIcons.externalLink, size: context.iconSize(18), color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (compact) return _compactImage(context, scheme);
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CornerClip(
          corners: context.corners(12),
          child: SizedBox(
            width: maxWidth,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  file.bytes != null
                      ? Image.memory(file.bytes!, fit: BoxFit.cover)
                      : NetworkContentImage(
                          url: _url,
                          headers: headers,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: context.surfaceColor(SurfaceRole.inset),
                            alignment: Alignment.center,
                            child: Icon(AppIcons.imageOff, color: scheme.onSurfaceVariant),
                          ),
                          loadingBuilder: (_, child, progress) => progress == null ? child : const SizedBox(),
                        ),
                  if (file.isGif)
                    PositionedDirectional(
                      start: 8,
                      top: 8,
                      child: Container(
                        padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                        decoration: ShapeDecoration(
                          color: Colors.black54,
                          shape: context.style.shapeOf(context.corners(6)),
                        ),
                        child: Text(
                          'GIF',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: context.text.small,
                            fontWeight: context.weight(700),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: context.space(5)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              file.isGif ? AppIcons.clapperboard : AppIcons.image,
              size: context.iconSize(13),
              color: scheme.onSurfaceVariant,
            ),
            SizedBox(width: context.space(4)),
            Flexible(
              child: Text(
                file.isGif ? context.l10n.gif(file.humanSize) : file.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
    return GestureDetector(
      // A stored photo opens like the workspace's own: a card window on the
      // desk on wide screens, else a bottom sheet. One only in memory (not
      // sent yet) opens full screen.
      onTap: () => file.id.isEmpty && file.bytes != null
          ? Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MediaPreviewScreen(file: file, headers: headers, bytes: file.bytes, url: _url),
              ),
            )
          : openSharedFile(context, file: file, url: _url, headers: headers, download: fetchBytes),
      child: child,
    );
  }

  /// The picture alone, in its own proportions (wide ones no wider than 4:3's height, tall ones no taller than 4:5), rounded to sit
  /// inside a message's thin frame.
  Widget _compactImage(BuildContext context, ColorScheme scheme) {
    final corners = BorderRadius.circular(radius ?? context.corner(14));
    Widget picture(double aspect) => CornerClip(
      corners: corners,
      child: SizedBox(
        width: maxWidth,
        child: AspectRatio(
          aspectRatio: aspect,
          child: Stack(
            fit: StackFit.expand,
            children: [
              file.bytes != null
                  ? Image.memory(file.bytes!, fit: BoxFit.cover)
                  : NetworkContentImage(
                      url: _url,
                      headers: headers,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: context.surfaceColor(SurfaceRole.inset),
                        alignment: Alignment.center,
                        child: Icon(AppIcons.imageOff, color: scheme.onSurfaceVariant),
                      ),
                      loadingBuilder: (_, child, progress) =>
                          progress == null ? child : ColoredBox(color: context.surfaceColor(SurfaceRole.inset)),
                    ),
              if (file.isGif)
                PositionedDirectional(
                  start: 8,
                  top: 8,
                  child: Container(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                    decoration: ShapeDecoration(
                      color: Colors.black54,
                      shape: context.style.shapeOf(context.corners(6)),
                    ),
                    child: Text(
                      'GIF',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                      ),
                    ),
                  ),
                ),
              if (overlay != null) PositionedDirectional(end: 7, bottom: 6, child: overlay!),
            ],
          ),
        ),
      ),
    );
    final key = file.id.isNotEmpty ? file.id : _url;
    final tap = file.id.isEmpty && file.bytes != null
        ? () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MediaPreviewScreen(file: file, headers: headers, bytes: file.bytes, url: _url),
            ),
          )
        : () => openSharedFile(context, file: file, url: _url, headers: headers, download: fetchBytes);
    return GestureDetector(
      onTap: tap,
      child: _NaturalAspect(
        cacheKey: key,
        bytes: file.bytes,
        url: file.bytes == null ? _url : null,
        headers: headers,
        builder: picture,
      ),
    );
  }

  Widget _fallbackMediaCard(BuildContext context, IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: context.surfaceColor(SurfaceRole.inset),
      shape: context.style.shapeOf(context.corners(12)),
      child: InkWell(
        customBorder: context.style.shapeOf(context.corners(12)),
        onTap: () => _openExternal(),
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: scheme.primary, size: context.iconSize(22)),
              SizedBox(width: context.space(8)),
              Text(label, style: TextStyle(fontSize: context.text.small)),
              SizedBox(width: context.space(6)),
              Icon(AppIcons.externalLink, size: context.iconSize(15)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _document(BuildContext context, ColorScheme scheme) {
    final color = _docColor(context, file);
    final ext = file.extension.isEmpty ? 'FILE' : file.extension.toUpperCase();
    return Material(
      color: context.surfaceColor(SurfaceRole.inset),
      shape: context.style.shapeOf(context.corners(12)),
      child: InkWell(
        customBorder: context.style.shapeOf(context.corners(12)),
        onTap: () => _open(context),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 46,
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: .16),
                  shape: context.style.shapeOf(
                    context.corners(12),
                    side: BorderSide(color: color.withValues(alpha: .4)),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  ext,
                  style: TextStyle(color: color, fontWeight: context.weight(700), fontSize: context.text.small),
                ),
              ),
              SizedBox(width: context.space(10)),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth - 70),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.small),
                      ),
                      SizedBox(height: context.space(2)),
                      Text(
                        context.l10n.tapToOpen(file.humanSize),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: context.space(4)),
              IconButton(
                tooltip: context.l10n.download,
                visualDensity: VisualDensity.compact,
                onPressed: () => _downloadAndOpen(context),
                icon: Icon(AppIcons.download, color: scheme.onSurfaceVariant, size: context.iconSize(20)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens a stored document or page the way the workspace's files open
  /// (a desk card window on wide screens, else a bottom sheet), shown by
  /// the same viewer: PDFs, books, documents, sheets, slides, code. One not
  /// stored yet is downloaded instead.
  void _open(BuildContext context) {
    if (file.id.isEmpty) {
      _downloadAndOpen(context);
      return;
    }
    openSharedFile(context, file: file, url: _url, headers: headers, download: fetchBytes);
  }

  Color _docColor(BuildContext context, UploadedFile file) {
    if (file.mime.contains('pdf')) return AppColors.dangerOf(context);
    if (file.mime.contains('sheet') ||
        file.mime.contains('excel') ||
        ['xls', 'xlsx', 'csv', 'tsv'].contains(file.extension)) {
      return AppColors.successOf(context);
    }
    if (file.mime.contains('presentation') ||
        file.mime.contains('powerpoint') ||
        ['ppt', 'pptx', 'key'].contains(file.extension)) {
      return AppColors.warningOf(context);
    }
    if (file.mime.contains('zip') ||
        file.mime.contains('compressed') ||
        ['zip', 'rar', '7z', 'tar', 'gz'].contains(file.extension)) {
      return AppColors.primaryOf(context);
    }
    return AppColors.primaryOf(context);
  }

  Future<void> _openExternal() async {
    final uri = Uri.parse(_url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _downloadAndOpen(BuildContext context) async {
    try {
      // On web, the browser handles the download via the Content-Disposition
      // header on the content URL; there is no writable filesystem.
      if (kIsWeb) {
        final uri = Uri.parse(_url);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
      final bytes = await fetchBytes(file);
      if (!context.mounted) return;
      final saved = await saveBytes(file.name, bytes);
      if (!context.mounted) return;
      context.showMessage(
        saved.isEmpty ? context.l10n.couldNotSave(file.name) : context.l10n.downloaded2(file.name, saved),
      );
      if (saved.isNotEmpty) {
        try {
          await launchUrl(Uri.file(saved), mode: LaunchMode.externalApplication);
        } catch (_) {}
      }
    } catch (e) {
      if (!context.mounted) return;
      context.showMessage(context.l10n.downloadFailed(e));
    }
  }
}

/// What proportions a picture has, learned from the picture itself and remembered, so a photo takes its own shape in the list
/// (clamped to 4:5 .. 3:2) and the list does not jump when it loads again.
class _NaturalAspect extends StatefulWidget {
  const _NaturalAspect({required this.cacheKey, required this.builder, this.bytes, this.url, this.headers = const {}});
  final String cacheKey;
  final Uint8List? bytes;
  final String? url;
  final Map<String, String> headers;
  final Widget Function(double aspect) builder;

  static final Map<String, double> _known = {};

  @override
  State<_NaturalAspect> createState() => _NaturalAspectState();
}

class _NaturalAspectState extends State<_NaturalAspect> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _aspect;

  @override
  void initState() {
    super.initState();
    _aspect = _NaturalAspect._known[widget.cacheKey];
    if (_aspect == null) _resolve();
  }

  void _resolve() {
    final provider = widget.bytes != null
        ? MemoryImage(widget.bytes!) as ImageProvider
        : widget.url == null
        ? null
        : NetworkImage(widget.url!, headers: _headersFor(widget.url!, widget.headers));
    if (provider == null) return;
    final stream = provider.resolve(const ImageConfiguration());
    final listener = ImageStreamListener((info, _) {
      final w = info.image.width, h = info.image.height;
      if (w > 0 && h > 0) {
        final a = (w / h).clamp(0.8, 1.5).toDouble();
        _NaturalAspect._known[widget.cacheKey] = a;
        if (mounted) setState(() => _aspect = a);
      }
      _detach();
    }, onError: (_, _) => _detach());
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  // The same headers the picture itself is loaded with, so both share one cache entry (one download).
  static Map<String, String>? _headersFor(String url, Map<String, String> h) {
    final r = mediaRequestHeaders(url, h);
    return r.isEmpty ? null : r;
  }

  void _detach() {
    final l = _listener;
    if (l != null) _stream?.removeListener(l);
    _listener = null;
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_aspect ?? 4 / 3);
}
