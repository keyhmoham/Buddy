import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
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
          child: show ? const MusicMiniBar() : const SizedBox(width: double.infinity),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: show, child: child),
        ),
      ],
    );
  }
}

/// The track that plays, with play and pause, its progress as a line under it, and a button that ends the music.
/// Tapping it opens the full player.
class MusicMiniBar extends ConsumerWidget {
  const MusicMiniBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(musicPlayerProvider);
    final track = state.current;
    if (track == null) return const SizedBox.shrink();
    final player = ref.read(musicPlayerProvider.notifier);
    final palette = context.palette;
    final tap = context.metrics.tap;
    return Material(
      color: context.surfaceColor(SurfaceRole.overlay),
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SizedBox(
                  width: tap,
                  height: tap,
                  child: IconButton(
                    onPressed: player.toggle,
                    icon: state.loading
                        ? SizedBox.square(
                            dimension: context.iconSize(20),
                            child: const CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            state.failed
                                ? AppIcons.refreshCw
                                : state.playing
                                ? AppIcons.pause
                                : AppIcons.play,
                            color: palette.accent,
                          ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: inlineText(context, 'Open the music player', 'باز کردن پخش‌کننده موسیقی'),
                    child: InkWell(
                      onTap: () => openMusicPlayer(appNavigatorKey.currentContext ?? context),
                      child: SizedBox(
                        height: tap,
                        child: Row(
                          children: [
                            MusicCover(name: track.title, size: context.space(32), corner: context.space(8)),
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
                                      fontSize: context.text.label,
                                      fontWeight: context.weight(700),
                                      color: palette.ink,
                                    ),
                                  ),
                                  if (track.subtitle.isNotEmpty)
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
                  width: tap,
                  height: tap,
                  child: IconButton(
                    onPressed: player.close,
                    icon: Icon(AppIcons.close, color: palette.secondary, size: context.iconSize(20)),
                  ),
                ),
              ],
            ),
            const _Progress(),
          ],
        ),
      ),
    );
  }
}

/// A thin line along the bottom of the bar: how much of the track has played.
class _Progress extends ConsumerWidget {
  const _Progress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final length = ref.watch(musicPlayerProvider.select((s) => s.length));
    final at = ref.watch(musicPositionProvider).value ?? Duration.zero;
    return LinearProgressIndicator(
      minHeight: 2,
      value: length <= Duration.zero ? 0 : (at.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0),
      backgroundColor: context.palette.divider,
    );
  }
}
