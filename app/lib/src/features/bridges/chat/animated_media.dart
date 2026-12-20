import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:video_player/video_player.dart';

import '../../../core/theme/app_spacing.dart';

/// A GIF, or an animated sticker, that a network sends as a short mp4/webm: it plays by itself, silently and in a loop, with no
/// controls (as Telegram draws it). [fallback] is drawn when this device has no video player or the clip cannot be opened.
class LoopingClip extends StatefulWidget {
  const LoopingClip({super.key, required this.url, required this.width, required this.height, required this.fallback, this.fit = BoxFit.cover, this.radius = AppSpacing.sm, this.onTap});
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
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: c == null
              ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
              : FittedBox(fit: widget.fit, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c))),
        ),
      ),
    );
  }
}

/// A Lottie sticker (Telegram's animated stickers, which the node sends as plain Lottie JSON), looping.
class LottieSticker extends StatelessWidget {
  const LottieSticker({super.key, required this.url, required this.size, required this.fallback});
  final String url;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Lottie.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.contain,
          repeat: true,
          animate: !MediaQuery.disableAnimationsOf(context),
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
}
