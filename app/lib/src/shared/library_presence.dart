import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/json_read.dart';
import '../data/providers.dart';
import '../data/services/buddy_service.dart';
import '../data/services/messenger_api.dart';

/// The library tabs a chat's drawer shows only once there is something to show in them: Links, GIFs, Media, Audio and
/// the space's Previews. Agents, Apps, Docs, and the space's own facilities are always there (they do more than list).
const Set<int> gatedLibraryTabs = {4, 5, 6, 7, 10, 11};

/// The Memory tab of the workspace library: its notes (AGENTS.md and each agent's own).
const int memoryTab = 10;

/// The Previews tab of the workspace library.
const int previewsTab = 11;

/// Whether a file of this [mime] belongs in library [tab]: 3 Docs, 4 Links, 5 GIFs, 6 Media, 7 Audio.
bool libraryTabMatches(int tab, String mime) {
  mime = mime.toLowerCase();
  switch (tab) {
    case 3:
      return mime.contains('pdf') || mime.contains('text') || mime.contains('markdown') || mime.contains('doc');
    case 4:
      return mime.contains('html') || mime.contains('url');
    case 5:
      return mime == 'image/gif';
    case 6:
      return mime.startsWith('image/') || mime.startsWith('video/');
    case 7:
      return mime.startsWith('audio/');
    default:
      return true;
  }
}

/// A room's library: its files and, for the [whole] library of a space, the
/// previews its computer publishes and the notes of its [agents] (their names,
/// a line each).
typedef RoomLibrary = ({String space, String room, bool whole, String agents});

/// Which gated tabs a room has something for. Read when its drawer opens
/// (never before, so that opening a chat costs nothing extra) and again once
/// something of it changed; what was known shows meanwhile.
final roomLibraryProvider = FutureProvider.family<Set<int>, RoomLibrary>((ref, of) async {
  ref
    ..watch(accountIdProvider)
    ..follow({'files', if (of.whole) 'computer'}, space: of.space, room: of.room);
  final service = ref.watch(buddyServiceProvider);
  final (files, previews, notes) = await (
    _kindsOfFiles(service, of.space, of.room),
    of.whole ? _hasPreviews(service, of.space) : Future.value(false),
    of.whole ? _hasNotes(ref, (space: of.space, agents: of.agents)) : Future.value(false),
  ).wait;
  return {...files, if (previews) previewsTab, if (notes) memoryTab};
});

/// Reads up to three pages of a room's files, and stops once every kind has
/// been seen.
Future<Set<int>> _kindsOfFiles(BuddyService service, String space, String room) async {
  const kinds = {4, 5, 6, 7};
  final found = <int>{};
  for (var page = 0; page < 3 && !found.containsAll(kinds); page++) {
    final list = await service.fetchFiles(space, roomId: room, limit: 100, offset: page * 100);
    for (final file in list) {
      final mime = file['mime'] as String? ?? '';
      found.addAll(kinds.where((tab) => libraryTabMatches(tab, mime)));
    }
    if (list.length < 100) break;
  }
  return found;
}

Future<bool> _hasPreviews(BuddyService service, String space) async {
  try {
    final listed = asJsonMap(
      await service.invokeAction('spaces', 'proxy_list', body: {'space': space}, timeout: const Duration(seconds: 20)),
    );
    return asJsonMaps(listed['proxies'] ?? listed['previews']).any((p) => '${p['kind'] ?? 'preview'}' == 'preview');
  } catch (_) {
    return false;
  }
}

/// Whether the space has notes an agent or a person wrote, and when that was
/// looked up.
final _notesProvider = FutureProvider.family<({bool written, DateTime at}), ({String space, String agents})>((
  ref,
  of,
) async {
  ref.watch(accountIdProvider);
  final service = ref.watch(buddyServiceProvider);
  var written = false;
  for (final path in [
    'AGENTS.md',
    for (final agent in of.agents.split('\n'))
      if (agent.isNotEmpty) '.decillion/agents/$agent/AGENTS.md',
  ]) {
    try {
      final read = asJsonMap(
        await service.invokeAction(
          'spaces',
          'sandbox_files',
          body: {'space': of.space, 'operation': 'read', 'path': path},
          timeout: const Duration(seconds: 20),
        ),
      );
      written = '${read['content'] ?? read['data'] ?? ''}'.trim().isNotEmpty;
      if (written) break;
    } catch (_) {
      // No computer to read from: no notes to show either.
    }
  }
  return (written: written, at: DateTime.now());
});

/// A space with notes is remembered; one without is looked at again after a
/// few minutes, because reading a file of its computer is not free.
Future<bool> _hasNotes(Ref ref, ({String space, String agents}) of) async {
  final notes = _notesProvider(of);
  final known = ref.exists(notes) ? ref.read(notes).value : null;
  if (known != null && !known.written && DateTime.now().difference(known.at) > const Duration(minutes: 5)) {
    ref.invalidate(notes);
  }
  return (await ref.read(notes.future)).written;
}

/// Which gated tabs a messenger chat has something for: one read of a single
/// item per kind, in turn (a network that limits searches is asked gently). A
/// drawer opened again more than a minute later asks again.
final messengerLibraryProvider = FutureProvider.family<Set<int>, ({MessengerApi api, String chat})>((ref, of) async {
  const kinds = {
    4: ['links'],
    5: ['gif'],
    6: ['media'],
    7: ['audio', 'voice'],
  };
  ref.watch(accountIdProvider);
  final at = DateTime.now();
  ref.onResume(() {
    if (DateTime.now().difference(at) > const Duration(minutes: 1)) ref.invalidateSelf();
  });
  final found = <int>{};
  for (final MapEntry(key: tab, value: kinds) in kinds.entries) {
    for (final kind in kinds) {
      final page = await of.api.library(of.chat, kind: kind, before: '', limit: 1);
      if (page.items.isNotEmpty) {
        found.add(tab);
        break;
      }
    }
  }
  return found;
});
