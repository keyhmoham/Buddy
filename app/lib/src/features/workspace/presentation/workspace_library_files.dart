import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/format_bytes.dart';
import '../../../data/paged.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/near_end.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/skeleton.dart';
import '../data/space_files.dart';
import 'workspace_library_cards.dart';

class LibraryEmpty extends StatelessWidget {
  const LibraryEmpty({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) => PanelEmpty(
        compact: true,
        icon: icon,
        title: context.l10n.nothingHere,
        message: message,
      );
}

/// File-backed library content for the Docs/Links/GIFs/Media/Audio tabs.
class LibraryFilesList extends ConsumerWidget {
  const LibraryFilesList({super.key, required this.spaceId, required this.roomId, required this.kind});
  final String spaceId;
  final String roomId;

  /// The tab: 3 Docs, 4 Links, 5 GIFs, 6 Media, 7 Audio.
  final int kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = spaceFilesProvider((space: spaceId, room: roomId, tab: kind));
    final read = spaceId.isEmpty ? null : ref.watch(provider);
    if (read != null && read.isLoading && !read.hasValue) return const SkeletonList();
    final pages = read?.value ?? const Paged<Map<String, dynamic>>([]);
    final files = pages.items;
    final wantsMore = pages.hasMore && pages.moreError == null;
    if (files.isEmpty) {
      return Center(
        child: Padding(
          padding: context.insets(const EdgeInsets.all(18)),
          child: Text(
            context.l10n.noFilesInThisWorkspaceYet,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.text.small,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return NearEnd(
      fill: true,
      onNear: () {
        if (wantsMore) unawaited(ref.read(provider.notifier).more());
      },
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: files.length + (wantsMore ? 1 : 0),
        separatorBuilder: (_, _) => SizedBox(height: context.space(7)),
        itemBuilder: (context, index) {
          if (index >= files.length) return const SkeletonListTile();
          final file = files[index];
          final mime = file['mime'] as String? ?? '';
          final size = (file['size'] as num?)?.toInt() ?? 0;
          return LibraryCard(
            title: file['name'] as String? ?? 'file',
            icon: _iconFor(mime),
            subtitle: [
              if (mime.isNotEmpty) mime,
              if (size > 0) sizeLabel(size),
            ].join(' · '),
          );
        },
      ),
    );
  }

  IconData _iconFor(String mime) {
    if (mime.startsWith('image/')) return AppIcons.image;
    if (mime.startsWith('video/')) return AppIcons.clapperboard;
    if (mime.startsWith('audio/')) return AppIcons.audioLines;
    if (mime.contains('pdf')) return AppIcons.fileText;
    return AppIcons.file;
  }
}
