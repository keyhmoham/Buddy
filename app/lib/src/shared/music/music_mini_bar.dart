import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/chat_parts.dart';
import '../../design/widgets/corner_clip.dart';
import '../../design/widgets/page_metrics.dart';
import '../navigation/app_routes.dart';
import 'music_cover.dart';
import 'music_player.dart';
import 'music_player_page.dart';
import 'system_controls.dart';
import 'system_controls_actions.dart';

/// Puts the small player above every page of the app while music plays, as Telegram does: the pages move down under
/// it, so that nothing is covered, and it is gone when the music is closed. It stands outside the navigator, so
/// it has no tooltips (they need the navigator's overlay).
class MusicPlayerHost extends ConsumerWidget {
  const MusicPlayerHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The lock screen and the media keys follow what plays.
    ref.listen(musicPlayerProvider.select((s) => (s.current, s.playing)), (_, now) {
      final player = ref.read(musicPlayerProvider.notifier);
      announceMusic(
        now.$1,
        playing: now.$2,
        actions: SystemControlsActions(
          play: () => unawaited(player.resume()),
          pause: () => unawaited(player.pause()),
          next: () => unawaited(player.next()),
          previous: () => unawaited(player.previous()),
        ),
      );
    });
    final show = ref.watch(musicPlayerProvider.select((s) => s.current != null)) && !ref.watch(musicPageOpenProvider);
    // Two children always, so that the pages keep their state when the bar comes and goes.
    return Column(
      children: [
        AnimatedSize(
          duration: context.motion(180),
          curve: context.motionCurve,
          alignment: Alignment.topCenter,
          // Over the page's own colour, since nothing else is painted behind the bar.
          child: show
              ? ColoredBox(color: context.palette.page, child: const MusicMiniBar())
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: show, child: child),
        ),
      ],
    );
  }
}

/// The track that plays, as one floating island like the bars of the pages: its cover, its name and who made it, a
/// round play and pause button and a close button, with the track's progress as a line along the island's bottom
/// edge. Tapping the name opens the full player.
class MusicMiniBar extends ConsumerWidget {
  const MusicMiniBar({super.key});

  /// The island's height, and the space over it and beside it.
  static const _height = 56.0, _top = 4.0, _side = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(musicPlayerProvider);
    final track = state.current;
    if (track == null) return const SizedBox.shrink();
    final player = ref.read(musicPlayerProvider.notifier);
    final palette = context.palette;
    final tap = context.metrics.tap;
    final play = tap - context.space(8);
    return Padding(
      padding: EdgeInsets.fromLTRB(_side, MediaQuery.paddingOf(context).top + _top, _side, 0),
      child: SizedBox(
        height: _height,
        child: ChatIsland(
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: inlineText(context, 'Open the music player', 'باز کردن پخش\u200cکننده موسیقی'),
                        child: InkWell(
                          onTap: () => openMusicPlayer(appNavigatorKey.currentContext ?? context),
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(start: context.space(8)),
                            child: Row(
                              children: [
                                MusicCover(
                                  name: track.title,
                                  size: _height - 2 * context.space(8),
                                  corner: context.space(10),
                                ),
                                SizedBox(width: context.space(10)),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: context.text.body,
                                          fontWeight: context.weight(700),
                                          color: palette.ink,
                                        ),
                                      ),
                                      if (track.subtitle.isNotEmpty || state.failed)
                                        Text(
                                          state.failed ? context.l10n.cannotPlayHere : track.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: context.text.small, color: palette.secondary),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: play,
                      height: play,
                      child: IconButton.filled(
                        onPressed: player.toggle,
                        style: IconButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: Colors.white,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: state.loading
                            ? SizedBox.square(
                                dimension: context.iconSize(18),
                                child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(
                                state.failed
                                    ? AppIcons.refreshCw
                                    : state.playing
                                    ? AppIcons.pause
                                    : AppIcons.play,
                                size: context.iconSize(20),
                              ),
                      ),
                    ),
                    SizedBox(
                      width: tap,
                      height: tap,
                      child: IconButton(
                        onPressed: player.close,
                        icon: Icon(AppIcons.close, color: palette.secondary, size: context.iconSize(20)),
                      ),
                    ),
                    SizedBox(width: context.space(4)),
                  ],
                ),
                const Positioned(left: _side + 4, right: _side + 4, bottom: 4, child: _Progress()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A line along the island's bottom: the part of the track that has played, from the start edge.
class _Progress extends ConsumerWidget {
  const _Progress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final length = ref.watch(musicPlayerProvider.select((s) => s.length));
    final at = ref.watch(musicPositionProvider).value ?? Duration.zero;
    final done = length <= Duration.zero ? 0.0 : (at.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0);
    // A progress bar is not mirrored in right-to-left languages (Material's bidirectionality guidance): it fills
    // from the left, as the seek bar of the full player does.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: CornerClip(
        corners: BorderRadius.circular(2),
        child: SizedBox(
          height: 3,
          child: ColoredBox(
            color: context.palette.divider,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: done,
                heightFactor: 1,
                child: ColoredBox(color: context.palette.accent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
