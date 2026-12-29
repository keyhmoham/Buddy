import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/network/cached_image.dart';

/// Whether the clips of a page that plays by itself are silent. What the person chose holds until the app closes. Browsers
/// let a page start only a silent video, so there it begins silent.
final clipMutedProvider = NotifierProvider<ClipMuted, bool>(ClipMuted.new);

class ClipMuted extends Notifier<bool> {
  @override
  bool build() => kIsWeb;

  void toggle() => state = !state;
}

/// A short video without controls, for a page that is the player itself (reels, stories): the still until the first
/// frame is there, then the video, filling the box or whole in it ([fit]). The page says whether it plays.
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({
    super.key,
    required this.url,
    this.still,
    this.playing = true,
    this.muted = false,
    this.loop = false,
    this.fit = BoxFit.cover,
    this.onMoved,
    this.onEnd,
    this.onFailed,
  });
  final String url;

  /// What shows until the video does.
  final Widget? still;
  final bool playing, muted, loop;
  final BoxFit fit;

  /// How far it is, from 0 to 1.
  final ValueChanged<double>? onMoved;

  /// Told once when a video that does not [loop] is over.
  final VoidCallback? onEnd;
  final VoidCallback? onFailed;

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  VideoPlayerController? _clip;
  bool _ready = false, _over = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void didUpdateWidget(ClipPlayer old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      unawaited(_clip?.dispose());
      _clip = null;
      _ready = _over = false;
      unawaited(_open());
    } else {
      if (old.muted != widget.muted) unawaited(_clip?.setVolume(widget.muted ? 0 : 1));
      if (old.playing != widget.playing) _go();
    }
  }

  Future<void> _open() async {
    final url = widget.url;
    if (url.isEmpty) return;
    try {
      // Kept on the device from the last time, or streamed.
      final file = await localMedia(url, maxBytes: 48 << 20, wait: false);
      if (!mounted || url != widget.url) return;
      final clip = _clip = file != null
          ? VideoPlayerController.file(file)
          : VideoPlayerController.networkUrl(Uri.parse(url));
      await clip.initialize();
      if (!mounted || _clip != clip) return;
      await clip.setLooping(widget.loop);
      await clip.setVolume(widget.muted ? 0 : 1);
      if (!mounted || _clip != clip) return;
      clip.addListener(_moved);
      setState(() => _ready = true);
      _go();
    } catch (_) {
      if (mounted && url == widget.url) widget.onFailed?.call();
    }
  }

  void _go() {
    if (!_ready) return;
    unawaited(widget.playing ? _clip?.play() : _clip?.pause());
  }

  void _moved() {
    final v = _clip?.value;
    if (!mounted || v == null || v.duration <= Duration.zero) return;
    final at = v.position.inMilliseconds / v.duration.inMilliseconds;
    widget.onMoved?.call(at.clamp(0, 1));
    if (!widget.loop && !_over && v.isCompleted) {
      _over = true;
      widget.onEnd?.call();
    }
  }

  @override
  void dispose() {
    unawaited(_clip?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = _clip;
    return Stack(
      fit: StackFit.expand,
      children: [
        ?widget.still,
        if (_ready && clip != null)
          FittedBox(
            fit: widget.fit,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: clip.value.size.width <= 0 ? 9 : clip.value.size.width,
              height: clip.value.size.height <= 0 ? 16 : clip.value.size.height,
              child: VideoPlayer(clip),
            ),
          ),
      ],
    );
  }
}
