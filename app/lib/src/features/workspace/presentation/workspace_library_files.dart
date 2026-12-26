import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/library_presence.dart';
import 'workspace_library_cards.dart';

class LibraryEmpty extends StatelessWidget {
  const LibraryEmpty({required this.icon, required this.message});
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
class LibraryFilesList extends StatefulWidget {
  const LibraryFilesList({
    required this.spaceId,
    required this.roomId,
    required this.kind,
    this.fileRevision = 0,
    this.dependencies,
  });
  final String spaceId;
  final String roomId;
  final int kind;
  final int fileRevision;
  final AppDependencies? dependencies;
  @override
  State<LibraryFilesList> createState() => _LibraryFilesListState();
}

class _LibraryFilesListState extends State<LibraryFilesList> {
  static const _pageSize = 50;
  List<Map<String, dynamic>> _files = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LibraryFilesList old) {
    super.didUpdateWidget(old);
    if (old.spaceId != widget.spaceId ||
        old.roomId != widget.roomId ||
        old.kind != widget.kind ||
        old.fileRevision != widget.fileRevision) {
      _load();
    }
  }

  Future<void> _load({bool more = false}) async {
    final deps = widget.dependencies;
    if (deps == null || widget.spaceId.isEmpty) {
      setState(() {
        _files = const [];
        _loading = false;
      });
      return;
    }
    if (more) {
      if (_loadingMore || !_hasMore || _loading) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() => _loading = true);
    }
    try {
      final offset = more ? _offset : 0;
      final all = await deps.service.fetchFiles(
        widget.spaceId,
        roomId: widget.roomId,
        limit: _pageSize,
        offset: offset,
      );
      final files = all.where(_matchesKind).toList();
      if (!mounted) return;
      setState(() {
        if (more) {
          _files = [..._files, ...files];
          _offset += all.length;
        } else {
          _files = files;
          _offset = all.length;
        }
        _hasMore = all.length >= _pageSize;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _files = const [];
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  bool _matchesKind(Map<String, dynamic> file) => libraryTabMatches(widget.kind, file['mime'] as String? ?? '');

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SkeletonList();
    if (_files.isEmpty) {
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
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (_hasMore && !_loadingMore && n.metrics.extentAfter < 250) {
          unawaited(_load(more: true));
        }
        return false;
      },
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: _files.length + (_hasMore || _loadingMore ? 1 : 0),
        separatorBuilder: (_, __) => SizedBox(height: context.space(7)),
        itemBuilder: (context, index) {
          if (index >= _files.length) {
            return const SkeletonListTile();
          }
          final file = _files[index];
          final name = file['name'] as String? ?? 'file';
          final mime = file['mime'] as String? ?? '';
          final size = (file['size'] as num?)?.toInt() ?? 0;
          return LibraryListCard(
            label: name,
            icon: _iconFor(mime),
            kind: 3,
            index: index,
            subtitle: '$mime · ${_humanSize(size)}',
            dependencies: widget.dependencies,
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

  static String _humanSize(int bytes) =>
      appDigits(_humanSizeText(bytes));

  static String _humanSizeText(int bytes) {
    if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes B';
  }
}
