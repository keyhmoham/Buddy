import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/paged.dart';
import '../../../data/providers.dart';
import '../../../shared/library_presence.dart';

/// The files of a space's room that belong in one tab of its library (a
/// number of [libraryTabMatches]), newest first.
final spaceFilesProvider = AsyncNotifierProvider.autoDispose
    .family<SpaceFiles, Paged<Map<String, dynamic>>, ({String space, String room, int tab})>(SpaceFiles.new);

class SpaceFiles extends PagedNotifier<Map<String, dynamic>> {
  SpaceFiles(this.of);
  final ({String space, String room, int tab}) of;

  static const _pageSize = 50;

  /// How many files of any kind were read.
  int _read = 0;

  @override
  Future<Paged<Map<String, dynamic>>> build() {
    ref.follow(const {'files'}, space: of.space, room: of.room);
    return super.build();
  }

  @override
  Object idOf(Map<String, dynamic> item) => item['id'] as Object? ?? item;

  @override
  Future<({List<Map<String, dynamic>> items, bool more})> read(List<Map<String, dynamic>> before) async {
    // The node knows no kinds: a page without a file for this tab hands over
    // to the next, so that every read shows something new.
    while (true) {
      final page = await ref
          .read(buddyServiceProvider)
          .fetchFiles(of.space, roomId: of.room, limit: _pageSize, offset: _read);
      _read += page.length;
      final more = page.length >= _pageSize;
      final items = [
        for (final file in page)
          if (libraryTabMatches(of.tab, file['mime'] as String? ?? '')) file,
      ];
      if (items.isNotEmpty || !more || !ref.mounted) return (items: items, more: more);
    }
  }
}
