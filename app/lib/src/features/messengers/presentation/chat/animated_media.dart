import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/cached_image.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/corner_clip.dart';

/// A GIF, or an animated sticker, that a network sends as a short mp4/webm: it plays by itself, silently and in a loop, with no
/// controls (as Telegram draws it). [fallback] is drawn when this device has no video player or the clip cannot be opened.
class LoopingClip extends StatefulWidget {
  const LoopingClip({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.radius = AppSpacing.sm,
    this.onTap,
  });
  final String url;
  final double width;
  final double height;
  final Widget fallback;
  final BoxFit fit;
  final double radius;
  final VoidCallback? onTap;

  @override
  State<LoopingClip> createState() => _LoopingClipState();
}

class _LoopingClipState extends State<LoopingClip> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      // Streamed the first time, so that it starts at once, and kept in the background: after that it plays from this device.
      final file = await localMedia(widget.url, maxBytes: 32 << 20, wait: false);
      final options = VideoPlayerOptions(mixWithOthers: true);
      final c = file != null
          ? VideoPlayerController.file(file, videoPlayerOptions: options)
          : VideoPlayerController.networkUrl(Uri.parse(widget.url), videoPlayerOptions: options);
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted) {
        await c.dispose();
        return;
      }
      await c.play();
      setState(() => _c = c);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_failed) return widget.fallback;
    return GestureDetector(
      onTap: widget.onTap,
      child: CornerClip(
        corners: BorderRadius.circular(widget.radius),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: c == null
              ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
              : FittedBox(
                  fit: widget.fit,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
                ),
        ),
      ),
    );
  }
}

/// A Lottie sticker (Telegram's animated stickers, which the node sends as plain Lottie JSON), looping.
/// Kept on this device after the first time, so it draws at once and offline.
class LottieSticker extends StatefulWidget {
  const LottieSticker({super.key, required this.url, required this.size, required this.fallback});
  final String url;
  final double size;
  final Widget fallback;

  @override
  State<LottieSticker> createState() => _LottieStickerState();
}

class _LottieStickerState extends State<LottieSticker> {
  late Future<Uint8List?> _bytes = _read();

  Future<Uint8List?> _read() async => (await localMedia(widget.url, maxBytes: 8 << 20))?.readAsBytes();

  @override
  void didUpdateWidget(LottieSticker old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    Widget err(BuildContext _, Object _, StackTrace? _) => widget.fallback;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: FutureBuilder<Uint8List?>(
        future: _bytes,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
          final bytes = snap.data;
          return bytes != null
              ? Lottie.memory(
                  bytes,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.contain,
                  repeat: true,
                  animate: animate,
                  errorBuilder: err,
                )
              : Lottie.network(
                  widget.url,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.contain,
                  repeat: true,
                  animate: animate,
                  errorBuilder: err,
                );
        },
      ),
    );
  }
}
