import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/cached_image.dart';
import '../../design/theme/style_context.dart';
import '../../design/theme/telegram_chat_style.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/audio_waveform.dart';
import '../music/music_player.dart';

/// An inline playable audio/voice bubble using just_audio: a round play
/// button, the clip's waveform filling up as it plays (tap or drag it to
/// seek) and its time. Falls back to a passive card when the current
/// platform cannot play network audio.
class AudioBubble extends ConsumerStatefulWidget {
  const AudioBubble({
    super.key,
    required this.url,
    required this.headers,
    required this.mime,
    required this.durationLabel,
    this.mine = false,
    this.voice = true,
    this.seed,
    this.waveform,
    this.width = 190,
  });

  final String url;
  final Map<String, String> headers;
  final String mime;
  final String durationLabel;
  final bool mine;

  /// A voice note (a mic beside the time) rather than a music track.
  final bool voice;

  /// What the waveform is drawn from (defaults to [url]).
  final String? seed;

  /// Real loudness bars from the upload when present.
  final List<int>? waveform;

  /// The waveform's width.
  final double width;

  @override
  ConsumerState<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends ConsumerState<AudioBubble> {
  AudioPlayer? _player;
  bool _playing = false;
  bool _loading = false;
  bool _failed = false;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final player = AudioPlayer();
      // A chat's audio is played from this device when it is already kept here. The first time it is streamed, so that it can
      // start at once, and kept in the background for next time: a long recording must not be downloaded whole before it plays.
      final file = await localMedia(widget.url, maxBytes: 64 << 20, wait: false);
      await player.setAudioSource(
        file != null ? AudioSource.file(file.path) : AudioSource.uri(Uri.parse(widget.url), headers: widget.headers),
      );
      if (!mounted) {
        await player.dispose();
        return;
      }
      _player = player;
      _posSub = player.positionStream.listen((_) {
        if (mounted) setState(() {});
      });
      _stateSub = player.playerStateStream.listen((st) {
        if (!mounted) return;
        setState(() {
          _playing = st.playing && st.processingState != ProcessingState.completed;
          _loading = st.processingState == ProcessingState.loading;
        });
      });
      setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _toggle() async {
    final p = _player;
    if (p == null) return;
    if (_playing) {
      await p.pause();
      return;
    }
    if (p.processingState == ProcessingState.completed) {
      await p.seek(Duration.zero);
    }
    // One sound at a time: the music player gives way to a voice note.
    unawaited(ref.read(musicPlayerProvider.notifier).pause());
    unawaited(p.play());
  }

  double get _progress {
    final p = _player;
    final total = p?.duration ?? Duration.zero;
    if (p == null || total.inMilliseconds <= 0) return 0;
    return (p.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }

  void _seek(double fraction) {
    final p = _player;
    final total = p?.duration;
    if (p == null || total == null || total.inMilliseconds <= 0) return;
    p.seek(Duration(milliseconds: (total.inMilliseconds * fraction).round()));
  }

  /// The time played while it plays, else the clip's length.
  String get _time {
    final p = _player;
    final total = p?.duration ?? Duration.zero;
    final pos = p?.position ?? Duration.zero;
    if (total.inSeconds <= 0 && pos.inSeconds <= 0) return widget.durationLabel;
    return _fmt(_playing || pos.inSeconds > 0 ? pos : total);
  }

  static String _fmt(Duration d) => appDigits(_fmtText(d));

  static String _fmtText(Duration d) {
    final m = d.inMinutes.toString();
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ...and a voice note gives way to music that starts.
    ref.listen(musicPlayerProvider.select((m) => m.playing), (_, playing) {
      if (playing && _playing) unawaited(_player?.pause());
    });
    // Telegram's voice message: a 44dp round button, the track in its own two blues or greens, the length below.
    final tg = TelegramChat.of(context);
    final tint = tg.fill(widget.mine);
    final muted = tg.time(widget.mine);
    const onTint = Colors.white;
    final ready = !_failed && _player != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: ready ? tint : tint.withValues(alpha: .35),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: ready && !_loading ? _toggle : null,
            child: SizedBox(
              width: TelegramChat.voiceButton,
              height: TelegramChat.voiceButton,
              child: Center(
                child: _loading || (!ready && !_failed)
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: onTint),
                      )
                    : Icon(
                        _failed
                            ? AppIcons.volumeX
                            : _playing
                            ? AppIcons.pause
                            : AppIcons.play,
                        size: context.iconSize(26),
                        color: onTint,
                      ),
              ),
            ),
          ),
        ),
        SizedBox(width: context.space(8)),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: widget.width,
              child: AudioWaveform(
                seed: widget.seed ?? widget.url,
                bars: widget.waveform,
                progress: _progress,
                onSeek: ready ? _seek : null,
                activeColor: tint,
                inactiveColor: tg.seek(widget.mine),
                height: 28,
              ),
            ),
            SizedBox(height: context.space(3)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _failed ? context.l10n.cannotPlayHere : _time,
                  style: TextStyle(
                    fontSize: context.text.small,
                    color: muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (widget.voice) ...[
                  SizedBox(width: context.space(4)),
                  Icon(AppIcons.mic, size: context.iconSize(12), color: muted),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
