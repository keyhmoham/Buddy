import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/format_clock.dart';
import '../../design/customization/app_style.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_sheet.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/sheet_body.dart';
import '../navigation/app_routes.dart';
import 'music_cover.dart';
import 'music_player.dart';

/// The queue in a sheet: what plays, in order, with the track that is on marked. A tap plays that one.
Future<void> showMusicQueue(BuildContext context) => showAppSheet<void>(context, const _Queue());

class _Queue extends ConsumerWidget {
  const _Queue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(musicPlayerProvider);
    final player = ref.read(musicPlayerProvider.notifier);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
      child: SheetBody(
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(context.l10n.queue),
            // The rest of the person's music, beyond this chat.
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => unawaited(AppRoutes.current.openMusicLibrary(context)),
                icon: const Icon(AppIcons.music),
                label: Text(inlineText(context, 'All my music', 'همه موسیقی‌های من')),
              ),
            ),
          ],
        ),
        body: ListView.builder(
          itemCount: state.queue.length,
          itemBuilder: (context, i) {
            final track = state.queue[i];
            final now = i == state.index;
            return AppRow(
              title: track.title,
              titleColor: now ? context.palette.accent : null,
              leading: MusicCover(name: track.title, size: context.metrics.avatar),
              subtitle: track.subtitle.isEmpty
                  ? null
                  : Text(
                      track.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppRow.subtitleStyle(context),
                    ),
              end: now
                  ? Icon(state.playing ? AppIcons.audioLines : AppIcons.pause, color: context.palette.accent)
                  : track.duration > Duration.zero
                  ? Text(appDigits(clockOf(track.duration)), style: AppRow.subtitleStyle(context))
                  : null,
              onTap: () => player.jumpTo(i),
            );
          },
        ),
      ),
    );
  }
}
