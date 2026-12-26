import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/l10n/l10n.dart';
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

/// Which gated tabs a room has something for, from its file library (and, with [previews], its published previews).
/// It reads up to [maxPages] pages of 100 files, and stops once every kind has been seen.
Future<Set<int>> probeRoomLibrary(BuddyService service, String spaceId, String roomId,
    {bool previews = false, List<String> memoryAgents = const [], bool memory = false, int maxPages = 3}) async {
  final found = <int>{};
  final files = <int>{4, 5, 6, 7};
  for (var page = 0; page < maxPages && !found.containsAll(files); page++) {
    final list = await service.fetchFiles(spaceId, roomId: roomId, limit: 100, offset: page * 100);
    for (final f in list) {
      final mime = f['mime'] as String? ?? '';
      for (final t in files) {
        if (libraryTabMatches(t, mime)) found.add(t);
      }
    }
    if (list.length < 100) break;
  }
  if (previews) {
    try {
      final listed = await service.invokeAction('spaces', 'proxy_list', body: {'space': spaceId}, timeout: const Duration(seconds: 20));
      final m = listed is Map ? listed : const <String, dynamic>{};
      final all = (m['proxies'] ?? m['previews']);
      if (all is List && all.any((p) => p is Map && '${p['kind'] ?? 'preview'}' == 'preview')) found.add(previewsTab);
    } catch (_) {}
  }
  if (memory && await _hasMemory(service, spaceId, memoryAgents)) found.add(memoryTab);
  return found;
}

final Map<String, ({bool has, DateTime at})> _memorySeen = {};

/// Whether the space has notes an agent (or a person) wrote: the shared AGENTS.md or an agent's own file. A space with
/// some is remembered; one without is looked at again after a few minutes, since reading a sandbox file is not free.
Future<bool> _hasMemory(BuddyService service, String spaceId, List<String> agents) async {
  final seen = _memorySeen[spaceId];
  if (seen != null && (seen.has || DateTime.now().difference(seen.at) < const Duration(minutes: 5))) return seen.has;
  var has = false;
  for (final path in ['AGENTS.md', for (final a in agents) appL10n.decillionAgentsAgentsMd(a)]) {
    try {
      final r = await service.invokeAction('spaces', 'sandbox_files',
          body: {'space': spaceId, 'operation': 'read', 'path': path}, timeout: const Duration(seconds: 20));
      final m = r is Map ? r : const <String, dynamic>{};
      if ('${m['content'] ?? m['data'] ?? ''}'.trim().isNotEmpty) {
        has = true;
        break;
      }
    } catch (_) {}
  }
  _memorySeen[spaceId] = (has: has, at: DateTime.now());
  return has;
}

/// Which gated tabs a messenger chat has something for: one read of a single item per kind, in turn (a network that
/// limits searches is asked gently).
Future<Set<int>> probeMessengerLibrary(MessengerApi api, String chatId) async {
  const kinds = <int, List<String>>{
    4: ['links'],
    5: ['gif'],
    6: ['media'],
    7: ['audio', 'voice'],
  };
  final found = <int>{};
  for (final e in kinds.entries) {
    for (final kind in e.value) {
      final page = await api.library(chatId, kind: kind, before: '', limit: 1);
      if (page.items.isNotEmpty) {
        found.add(e.key);
        break;
      }
    }
  }
  return found;
}

/// Reads which of a drawer's gated tabs have content when the drawer opens (never before, so opening a chat asks the
/// node for nothing extra) and tells [builder] with the answer; null until it is first known, unless an earlier visit
/// left one. A failed read keeps what was known.
class LibraryPresence extends StatefulWidget {
  const LibraryPresence({super.key, required this.probeKey, required this.probe, required this.builder});

  /// What the answer is for (the chat); a new key asks again.
  final String probeKey;
  final Future<Set<int>> Function() probe;
  final Widget Function(BuildContext context, Set<int>? present) builder;

  @override
  State<LibraryPresence> createState() => _LibraryPresenceState();
}

class _LibraryPresenceState extends State<LibraryPresence> {
  static final Map<String, Set<int>> _known = {};
  Set<int>? _present;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _present = _known[widget.probeKey];
    unawaited(_read());
  }

  @override
  void didUpdateWidget(covariant LibraryPresence old) {
    super.didUpdateWidget(old);
    if (old.probeKey != widget.probeKey) {
      _present = _known[widget.probeKey];
      unawaited(_read());
    }
  }

  Future<void> _read() async {
    final gen = ++_gen;
    final key = widget.probeKey;
    try {
      final found = await widget.probe();
      _known[key] = found;
      if (!mounted || gen != _gen) return;
      setState(() => _present = found);
    } catch (_) {
      // Keeps what it knew.
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _present);
}
