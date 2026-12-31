import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/format_clock.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_chip.dart';
import '../../design/widgets/floating_chat_header.dart';
import '../../design/widgets/page_metrics.dart';
import '../navigation/app_paths.dart';
import '../navigation/app_routes.dart';
import 'music_cover.dart';
import 'music_player.dart';

/// Opens the full player over the current page.
Future<void> openMusicPlayer(BuildContext context) => AppRoutes.current.open(context, AppPaths.musicPlayer);

/// The player in full, as Telegram's: the cover, what is playing, the seek bar, shuffle, previous, play, next,
/// repeat, and the queue.
class MusicPlayerPage extends ConsumerStatefulWidget {
  const MusicPlayerPage({super.key});

  @override
  ConsumerState<MusicPlayerPage> createState() => _MusicPlayerPageState();
}

class _MusicPlayerPageState extends ConsumerState<MusicPlayerPage> {
  late final MusicPageOpen _open = ref.read(musicPageOpenProvider.notifier);

  /// Speeds, in the order the button goes through them.
  static const _speeds = [1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    // The small player stands aside while this page is open (not while a page is being built).
    Future.microtask(() => _open.set(open: true));
  }

  @override
  void dispose() {
    Future.microtask(() => _open.set(open: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(musicPlayerProvider);
    final track = state.current;
    // The music was closed from here or elsewhere: nothing is left to show.
    if (track == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
      return const Scaffold();
    }
    final player = ref.read(musicPlayerProvider.notifier);
    final palette = context.palette;
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(FloatingChatPill.height),
        child: SafeArea(
          bottom: false,
          child: FloatingChatPill(
            start: IconButton(
              tooltip: inlineText(context, 'Close', 'بستن'),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(AppIcons.chevronDown),
            ),
            end: IconButton(
              tooltip: context.l10n.queue,
              onPressed: () => unawaited(AppRoutes.current.open(context, AppPaths.musicQueue)),
              icon: const Icon(AppIcons.listMusic),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  inlineText(context, 'Playing from', 'در حال پخش از'),
                  style: TextStyle(fontSize: context.text.small, color: palette.secondary),
                ),
                Text(
                  state.sourceTitle.isEmpty ? inlineText(context, 'Music', 'موسیقی') : state.sourceTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                ),
              ],
            ),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: context.space(16)),
                    Center(
                      child: AnimatedScale(
                        scale: state.playing ? 1 : .88,
                        duration: context.motion(260),
                        curve: context.motionCurve,
                        child: MusicCover(
                          name: track.title,
                          size: (box.maxWidth - 2 * context.metrics.gutter).clamp(160.0, 320.0),
                          corner: context.space(28),
                        ),
                      ),
                    ),
                    SizedBox(height: context.space(28)),
                    Text(
                      track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
                    ),
                    if (track.subtitle.isNotEmpty) ...[
                      SizedBox(height: context.space(4)),
                      Text(
                        state.failed ? context.l10n.cannotPlayHere : track.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.body, color: palette.secondary),
                      ),
                    ],
                    SizedBox(height: context.space(20)),
                    // Playback controls and the seek bar keep their direction in every language.
                    const Directionality(textDirection: TextDirection.ltr, child: _SeekBar()),
                    SizedBox(height: context.space(8)),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: _Controls(state: state, player: player),
                    ),
                    SizedBox(height: context.space(12)),
                    Center(
                      child: AppChips(
                        children: [
                          AppChip(
                            icon: AppIcons.zap,
                            label: appDigits('${state.speed}×'),
                            onTap: () => unawaited(
                              player.setSpeed(_speeds[(_speeds.indexOf(state.speed) + 1) % _speeds.length]),
                            ),
                          ),
                          AppChip(
                            icon: AppIcons.listMusic,
                            label: context.l10n.queue,
                            onTap: () => unawaited(AppRoutes.current.open(context, AppPaths.musicQueue)),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: context.space(16)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The track's seek bar with the time played and what is left: dragging it moves along the track.
class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar();

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// Where the thumb is while it is being dragged, in milliseconds; the playing position is not followed then.
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final length = ref.watch(musicPlayerProvider.select((s) => s.length));
    final at = ref.watch(musicPositionProvider).value ?? Duration.zero;
    final total = length.inMilliseconds.toDouble();
    final shown = (_drag ?? at.inMilliseconds.toDouble()).clamp(0.0, total <= 0 ? 1.0 : total);
    final style = TextStyle(
      fontSize: context.text.small,
      color: context.palette.secondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, elevation: 0, pressedElevation: 0),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTrackColor: context.palette.accent,
            inactiveTrackColor: context.palette.divider,
            thumbColor: context.palette.accent,
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: total <= 0 ? 0 : shown,
            max: total <= 0 ? 1 : total,
            onChanged: total <= 0 ? null : (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              unawaited(ref.read(musicPlayerProvider.notifier).seek(Duration(milliseconds: v.round())));
              setState(() => _drag = null);
            },
          ),
        ),
        Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(appDigits(clockOf(Duration(milliseconds: shown.round()))), style: style),
              Text(total <= 0 ? '' : appDigits(clockOf(length)), style: style),
            ],
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.state, required this.player});

  final MusicState state;
  final MusicPlayer player;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final big = context.iconSize(36);
    Color tint({required bool on}) => on ? palette.accent : palette.secondary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: inlineText(context, 'Shuffle', 'پخش تصادفی'),
          isSelected: state.shuffle,
          onPressed: player.toggleShuffle,
          icon: Icon(AppIcons.shuffle, color: tint(on: state.shuffle)),
        ),
        IconButton(
          tooltip: context.l10n.previous,
          iconSize: context.iconSize(28),
          onPressed: player.previous,
          icon: const Icon(AppIcons.skipBack),
        ),
        IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: palette.accent, foregroundColor: Colors.white),
          tooltip: state.playing ? context.l10n.pause : context.l10n.play,
          iconSize: big,
          padding: context.insets(const EdgeInsets.all(16)),
          onPressed: player.toggle,
          icon: state.loading
              ? SizedBox.square(dimension: big, child: const CircularProgressIndicator(strokeWidth: 2.5))
              : Icon(
                  state.failed
                      ? AppIcons.refreshCw
                      : state.playing
                      ? AppIcons.pause
                      : AppIcons.play,
                ),
        ),
        IconButton(
          tooltip: context.l10n.next,
          iconSize: context.iconSize(28),
          onPressed: player.next,
          icon: const Icon(AppIcons.skipForward),
        ),
        IconButton(
          tooltip: switch (state.repeat) {
            MusicRepeat.off => inlineText(context, 'Repeat', 'تکرار'),
            MusicRepeat.all => inlineText(context, 'Repeat all', 'تکرار همه'),
            MusicRepeat.one => inlineText(context, 'Repeat this track', 'تکرار این آهنگ'),
          },
          onPressed: player.cycleRepeat,
          icon: Icon(
            state.repeat == MusicRepeat.one ? AppIcons.repeatOne : AppIcons.repeat,
            color: tint(on: state.repeat != MusicRepeat.off),
          ),
        ),
      ],
    );
  }
}
