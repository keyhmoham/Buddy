import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/format_clock.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/docked_panel.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/music/music_cover.dart';
import '../../../shared/music/music_player.dart';
import '../../../shared/music/music_track.dart';
import '../data/music_library.dart';

/// Opens the person's music.
Future<void> openMusicLibrary(BuildContext context) =>
    showPageOrDock<void>(context, (_) => const MusicLibraryPage());

/// All the music the person sent or received, in Decillion and in every messenger, newest first. A tap plays it in
/// the app's one player, with the rest of this list as its queue.
class MusicLibraryPage extends ConsumerWidget {
  const MusicLibraryPage({super.key});

  /// The queue of a tap: the list as it stood, read a page at a time.
  static MusicSource _queueOf(List<MusicTrack> tracks) {
    const page = 50;
    return MusicSource(
      id: 'library',
      title: '',
      load: (cursor) async {
        final from = int.tryParse(cursor) ?? 0;
        return MusicPage(
          tracks.skip(from).take(page).toList(),
          next: from + page < tracks.length ? '${from + page}' : '',
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider);
    final notifier = ref.read(musicLibraryProvider.notifier);
    final player = ref.read(musicPlayerProvider.notifier);
    final playingId = ref.watch(musicPlayerProvider.select((s) => s.current?.id));
    final palette = context.palette;
    final tracks = library.tracks;
    return Scaffold(
      appBar: PageAppBar(title: Text(inlineText(context, 'Music', 'موسیقی'))),
      body: tracks.isEmpty && !library.busy
          ? PanelEmpty(
              icon: AppIcons.music,
              title: inlineText(context, 'No music yet', 'هنوز موسیقی‌ای نیست'),
              message: inlineText(
                context,
                'Music sent or received in your chats, groups and spaces shows up here.',
                'موسیقی‌هایی که در گفتگوها، گروه‌ها و فضاهایتان فرستاده یا گرفته‌اید اینجا نشان داده می‌شود.',
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
              itemCount: tracks.length + 1,
              itemBuilder: (context, i) {
                if (i == tracks.length) {
                  return _Status(
                    library: library,
                    onMore: notifier.canLookFurther ? () => unawaited(notifier.more()) : null,
                  );
                }
                final track = tracks[i];
                final now = track.id == playingId;
                return AppRow(
                  title: track.title,
                  titleColor: now ? palette.accent : null,
                  leading: MusicCover(name: track.title, size: context.metrics.avatar),
                  subtitle: Text(
                    [track.subtitle, if (track.chat.isNotEmpty && track.chat != track.subtitle) track.chat].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.subtitleStyle(context),
                  ),
                  end: now
                      ? Icon(AppIcons.audioLines, color: palette.accent)
                      : track.duration > Duration.zero
                      ? Text(appDigits(clockOf(track.duration)), style: AppRow.subtitleStyle(context))
                      : null,
                  onTap: () => unawaited(player.play(track, source: _queueOf(tracks))),
                );
              },
            ),
    );
  }
}

/// How far the looking has gone, and a way to go on.
class _Status extends StatelessWidget {
  const _Status({required this.library, required this.onMore});

  final MusicLibraryState library;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: context.text.small, color: context.palette.secondary);
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 16)),
      child: Column(
        children: [
          if (library.busy)
            const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
          else ...[
            Text(
              appDigits(
                inlineText(
                  context,
                  'Looked through ${library.looked} of ${library.places} chats and spaces',
                  'در ${library.looked} گفتگو و فضا از ${library.places} جست‌وجو شد',
                ),
              ),
              textAlign: TextAlign.center,
              style: style,
            ),
            if (library.failed > 0)
              Text(
                appDigits(
                  inlineText(
                    context,
                    '${library.failed} could not be read just now',
                    '${library.failed} مورد الان خوانده نشد',
                  ),
                ),
                textAlign: TextAlign.center,
                style: style,
              ),
            if (onMore != null)
              TextButton(onPressed: onMore, child: Text(inlineText(context, 'Look further', 'بیشتر بگرد'))),
          ],
        ],
      ),
    );
  }
}
