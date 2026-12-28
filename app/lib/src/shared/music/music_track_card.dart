import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/format_clock.dart';
import '../../design/theme/style_context.dart';
import '../../design/theme/telegram_chat_style.dart';
import '../../design/tokens/app_icons.dart';
import 'music_player.dart';
import 'music_track.dart';

/// A track in a message, in a chat of any messenger or a room of Decillion: a round play button, the title and who
/// made it, and the time. Playing it starts the app's one player on the music of that chat; it never plays by
/// itself, so two cards never sound together.
class MusicTrackCard extends ConsumerWidget {
  const MusicTrackCard({super.key, required this.track, this.source, this.mine = false, this.width = 220});

  final MusicTrack track;

  /// The chat or room the track is in, so that the music around it follows it.
  final MusicSource? source;
  final bool mine;

  /// The width of the title and the line under it.
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = ref.watch(musicPlayerProvider.select((s) => s.current?.id == track.id));
    final playing = here && ref.watch(musicPlayerProvider.select((s) => s.playing));
    final loading = here && ref.watch(musicPlayerProvider.select((s) => s.loading));
    final failed = here && ref.watch(musicPlayerProvider.select((s) => s.failed));
    final player = ref.read(musicPlayerProvider.notifier);
    final tg = TelegramChat.of(context);
    final tint = tg.fill(mine);
    void tap() => unawaited(here ? player.toggle() : player.play(track, source: source));
    return InkWell(
      onTap: tap,
      customBorder: const StadiumBorder(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: tint,
            shape: const CircleBorder(),
            child: SizedBox.square(
              dimension: TelegramChat.voiceButton,
              child: Center(
                child: loading
                    ? SizedBox.square(
                        dimension: context.iconSize(18),
                        child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(
                        failed
                            ? AppIcons.volumeX
                            : playing
                            ? AppIcons.pause
                            : AppIcons.play,
                        size: context.iconSize(26),
                        color: Colors.white,
                      ),
              ),
            ),
          ),
          SizedBox(width: context.space(10)),
          SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700), color: tg.text(mine)),
                ),
                SizedBox(height: context.space(2)),
                here ? _Elapsed(track: track, mine: mine, failed: failed) : _Line(_line(context), tg.time(mine)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The artist and the length, as far as the sender said.
  String _line(BuildContext context) => [
    if (track.artist.isNotEmpty) track.artist,
    if (track.duration > Duration.zero) appDigits(clockOf(track.duration)),
  ].join(' · ');
}

class _Line extends StatelessWidget {
  const _Line(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: context.text.small, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
  );
}

/// The time played of the track, while it is the one in the player.
class _Elapsed extends ConsumerWidget {
  const _Elapsed({required this.track, required this.mine, required this.failed});

  final MusicTrack track;
  final bool mine;
  final bool failed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = ref.watch(musicPositionProvider).value ?? Duration.zero;
    final length = ref.watch(musicPlayerProvider.select((s) => s.length));
    final tg = TelegramChat.of(context);
    final played = appDigits(clockOf(at));
    return _Line(
      failed
          ? context.l10n.cannotPlayHere
          : length > Duration.zero
          ? '$played / ${appDigits(clockOf(length))}'
          : played,
      tg.time(mine),
    );
  }
}
