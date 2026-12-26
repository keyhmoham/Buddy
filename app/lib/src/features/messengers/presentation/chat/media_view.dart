import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../core/network/image_load_error.dart';
import '../../../../data/messenger_plugins/plugin_contract.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/media/audio_bubble.dart';
import '../../../../shared/media/media_players.dart';
import '../../../../shared/media/video_bubble.dart';
import 'animated_media.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/theme/shapes.dart';

bool get _audioSupported {
  if (kIsWeb) return true;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows;
}

String humanSize(int b) =>
    appDigits(_humanSizeText(b));

String _humanSizeText(int b) {
  if (b <= 0) return '';
  if (b >= 1 << 30) return '${(b / (1 << 30)).toStringAsFixed(1)} GB';
  if (b >= 1 << 20) return '${(b / (1 << 20)).toStringAsFixed(1)} MB';
  return '${(b / 1024).ceil()} KB';
}

String durationLabel(int ms) =>
    appDigits(_durationLabelText(ms));

String _durationLabelText(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A message's file, photo, video, voice note or sticker, as the bubble draws it. The file
/// is fetched through the gateway with a short-lived token the gateway adds to the address.
class MessageMediaView extends StatefulWidget {
  const MessageMediaView({super.key, required this.message, required this.api, required this.foreground, this.hint, this.radius, this.fillWidth});
  final BridgedMessage message;
  final MessengerApi api;
  final Color foreground;
  final PluginMediaHint? hint;

  /// The corner of a picture or video; null is the app's small corner, 0 where it fills a bubble's edge.
  final double? radius;

  /// A picture or video in a bubble that frames it: shown this wide, whatever its own size, as Telegram does.
  final double? fillWidth;

  @override
  State<MessageMediaView> createState() => _MessageMediaViewState();
}

class _MessageMediaViewState extends State<MessageMediaView> {
  late Future<String> _url = widget.api.mediaUrl(widget.message.media!.url, chat: widget.message.chatId);
  bool _revealed = false;
  int _retry = 0;

  @override
  void didUpdateWidget(MessageMediaView old) {
    super.didUpdateWidget(old);
    if (old.message.media?.url != widget.message.media?.url) _url = widget.api.mediaUrl(widget.message.media!.url, chat: widget.message.chatId);
  }

  static const _maxW = 260.0;

  Size _size(BridgedMedia m, {double max = _maxW}) {
    final fill = widget.fillWidth;
    if (fill != null) {
      final h = m.width > 0 && m.height > 0 ? (fill * m.height / m.width).clamp(100.0, 440.0) : fill * .7;
      return Size(fill, h);
    }
    if (m.width > 0 && m.height > 0) {
      final w = m.width.toDouble().clamp(120.0, max);
      final h = (w * m.height / m.width).clamp(80.0, 340.0);
      return Size(w, h);
    }
    return const Size(_maxW, 180);
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final m = msg.media!;
    final scheme = Theme.of(context).colorScheme;
    if (m.mime == 'application/lottie+json') return _lottie(context, m);
    final isVideo = m.mime.startsWith('video/'); // an animated sticker or GIF sent as a video plays, it is not an image
    if (isVideo && (m.gif || msg.kind == 'sticker')) return _clip(context, m, sticker: msg.kind == 'sticker');
    final isImage = !isVideo && ((m.mime.startsWith('image/') && m.mime != 'image/svg+xml') || msg.kind == 'sticker' || msg.kind == 'image');
    if (isImage) return _image(context, m, sticker: msg.kind == 'sticker');
    if (msg.kind == 'audio' || m.mime.startsWith('audio/')) return _audio(context, m);
    if (msg.kind == 'video' || m.mime.startsWith('video/')) return _video(context, m);
    return _file(context, m, scheme);
  }

  Widget _image(BuildContext context, BridgedMedia m, {required bool sticker}) {
    final scheme = Theme.of(context).colorScheme;
    final size = sticker ? Size(m.width > 0 ? m.width.toDouble().clamp(80.0, 180.0) : 160.0, m.height > 0 ? m.height.toDouble().clamp(80.0, 180.0) : 160.0) : _size(m);
    final spoiler = (widget.hint?.spoiler ?? false) && !_revealed;
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        Widget child;
        if (snap.hasError) {
          child = _placeholder(scheme, AppIcons.imageOff, context.l10n.couldNotLoad);
        } else if (!snap.hasData) {
          child = _placeholder(scheme, null, '');
        } else {
          final url = snap.data!;
          Widget img = Image(
            key: ValueKey('img-${widget.message.id}-$_retry'),
            // Read from this device's disk after the first time: the node streams it from the network and keeps nothing.
            // Decoded at the size it is shown (capped), not the picture's own.
            image: cachedNetworkImage(url, cacheWidth: (size.width * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 1600)),
            width: size.width,
            height: size.height,
            fit: sticker ? BoxFit.contain : BoxFit.cover,
            gaplessPlayback: true,
            loadingBuilder: (c, w, p) => p == null ? w : _placeholder(scheme, null, ''),
            // Why it failed is shown (the node's answer), and a tap asks again.
            errorBuilder: (c, e, s) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _retry++),
              child: _placeholder(scheme, AppIcons.imageOff, '${context.l10n.couldNotLoad} · ${imageFailure(e)}'),
            ),
          );
          if (spoiler) img = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: img);
          child = GestureDetector(
            key: ValueKey('image-${widget.message.id}'),
            onTap: spoiler ? () => setState(() => _revealed = true) : () => _open(context, url, m),
            child: Stack(alignment: Alignment.center, children: [
              img,
              if (spoiler) _Pill(icon: AppIcons.eyeOff, label: context.l10n.spoilerTapToShow),
            ]),
          );
        }
        return CornerClip(
          corners: BorderRadius.circular(sticker ? 0 : (widget.radius ?? context.corner(8))),
          child: SizedBox(width: size.width, height: size.height, child: child),
        );
      },
    );
  }

  /// A GIF or video sticker: plays by itself in a loop, silently; a tap opens it as an ordinary video to watch with controls.
  Widget _clip(BuildContext context, BridgedMedia m, {required bool sticker}) {
    final scheme = Theme.of(context).colorScheme;
    final size = sticker ? const Size(160, 160) : _size(m);
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (snap.hasError) return _placeholder(scheme, AppIcons.imageOff, context.l10n.couldNotLoad);
        if (!snap.hasData) return SizedBox(width: size.width, height: size.height, child: _placeholder(scheme, null, ''));
        return LoopingClip(
          key: ValueKey('clip-${widget.message.id}'),
          url: snap.data!,
          width: size.width,
          height: size.height,
          fit: sticker ? BoxFit.contain : BoxFit.cover,
          radius: sticker ? 0 : (widget.radius ?? context.corner(8)),
          fallback: _video(context, m),
          onTap: sticker ? null : () => _watch(context, snap.data!, m),
        );
      },
    );
  }

  void _watch(BuildContext context, String url, BridgedMedia m) => showVideoViewer(context, url);

  Widget _lottie(BuildContext context, BridgedMedia m) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (!snap.hasData) return SizedBox(width: 160, height: 160, child: _placeholder(scheme, snap.hasError ? AppIcons.imageOff : null, snap.hasError ? context.l10n.couldNotLoad : ''));
        return LottieSticker(key: ValueKey('lottie-${widget.message.id}'), url: snap.data!, size: 160, fallback: _placeholder(scheme, AppIcons.imageOff, context.l10n.couldNotLoad));
      },
    );
  }

  Widget _placeholder(ColorScheme s, IconData? icon, String text) => Container(
        color: context.surfaceColor(SurfaceRole.inset),
        alignment: Alignment.center,
        child: icon == null
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: s.onSurfaceVariant), if (text.isNotEmpty) Text(text, style: TextStyle(color: s.onSurfaceVariant, fontSize: context.text.small))]),
      );

  Widget _audio(BuildContext context, BridgedMedia m) {
    final label = m.durationMs > 0 ? durationLabel(m.durationMs) : humanSize(m.size);
    if (!_audioSupported) return _file(context, m, Theme.of(context).colorScheme);
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox(width: 190, height: 44, child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))));
        return AudioBubble(
          url: snap.data!,
          headers: const {},
          mime: m.mime,
          durationLabel: label,
          mine: widget.message.sender.me,
          voice: m.voice,
          seed: widget.message.id,
        );
      },
    );
  }

  Widget _video(BuildContext context, BridgedMedia m) {
    final round = widget.hint?.circle ?? false;
    final size = _size(m, max: round ? 200 : _maxW);
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        if (!snap.hasData) return SizedBox(width: size.width, height: size.height, child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
        final player = VideoBubble(url: snap.data!, headers: const {}, mine: widget.message.sender.me, width: size.width, radius: round ? 999 : (widget.radius ?? context.corner(8)));
        return round ? ClipOval(child: SizedBox(width: size.width, height: size.width, child: player)) : player;
      },
    );
  }

  Widget _file(BuildContext context, BridgedMedia m, ColorScheme scheme) {
    final fg = widget.foreground;
    final name = m.name.isEmpty ? context.l10n.file : m.name;
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : '';
    return InkWell(
      key: ValueKey('file-${widget.message.id}'),
      customBorder: context.style.shape(AppSpacing.sm),
      onTap: () async {
        final url = await _url;
        final uri = Uri.tryParse(url);
        if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 2)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 40,
              decoration: ShapeDecoration(color: fg.withValues(alpha: .12), shape: context.style.shape(AppSpacing.xs + 2)),
              alignment: Alignment.center,
              child: ext.isEmpty || ext.length > 4 ? Icon(AppIcons.file, color: fg, size: context.iconSize(22)) : Text(ext, style: TextStyle(color: fg, fontSize: context.text.small, fontWeight: context.weight(700))),
            ),
            SizedBox(width: context.space(10)),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: context.weight(600))),
                if (m.size > 0) Text(humanSize(m.size), style: TextStyle(color: fg.withValues(alpha: .65), fontSize: context.text.small)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  void _open(BuildContext context, String url, BridgedMedia m) => showImageViewer(context, url, title: m.name);
}

/// A picture full screen, over whatever is showing: the one viewer, whether it was opened from a chat or from the drawer's grid.
void showImageViewer(BuildContext context, String url, {String title = ''}) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black87,
    pageBuilder: (_, __, ___) => ImageViewer(url: url, title: title),
    transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
  ));
}

/// A video or GIF full screen, over whatever is showing, playing at once with its own controls: the same one step a photo has, with no card to tap first.
void showVideoViewer(BuildContext context, String url) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: true,
    barrierColor: Colors.black,
    pageBuilder: (_, __, ___) => VideoViewer(url: url),
    transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
  ));
}

/// The full-screen video page: the player and a close button.
class VideoViewer extends StatelessWidget {
  const VideoViewer({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(child: SafeArea(child: NetworkVideoPlayer(url: url))),
          PositionedDirectional(
            top: MediaQuery.paddingOf(context).top + 4,
            start: 4,
            child: IconButton(tooltip: context.l10n.close, color: Colors.white, icon: const Icon(AppIcons.close), onPressed: () => Navigator.of(context).pop()),
          ),
        ]),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
        decoration: ShapeDecoration(color: Colors.black54, shape: context.style.shapeOf(context.corners(999))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: context.iconSize(14), color: Colors.white),
          SizedBox(width: context.space(6)),
          Text(label, style: TextStyle(color: Colors.white, fontSize: context.text.small)),
        ]),
      );
}

/// A photo full screen: pinch to zoom, tap or swipe away.
class ImageViewer extends StatelessWidget {
  const ImageViewer({super.key, required this.url, this.title = ''});
  final String url;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(toolbarHeight: kToolbarHeight, backgroundColor: Colors.transparent, foregroundColor: Colors.white, elevation: 0, title: Text(title, style: TextStyle(fontSize: context.text.body)), leading: IconButton(tooltip: context.l10n.close, icon: const Icon(AppIcons.close), onPressed: () => Navigator.of(context).pop())),
        body: Dismissible(
          key: const ValueKey('viewer'),
          direction: DismissDirection.vertical,
          onDismissed: (_) => Navigator.of(context).pop(),
          child: Center(
            child: InteractiveViewer(
              maxScale: 6,
              child: Image(image: cachedNetworkImage(url), fit: BoxFit.contain, errorBuilder: (c, e, s) => Icon(AppIcons.imageOff, color: Colors.white54, size: context.iconSize(48))),
            ),
          ),
        ),
      );
}
