import 'package:flutter/foundation.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../data/services/buddy_service.dart';

/// One search result: what its card shows, the entity's id when known, and
/// the record it came from (a chat, a post, a space row).
class SearchHit {
  const SearchHit(
    this.title, {
    this.subtitle,
    this.id = '',
    this.payload,
    this.avatar = '',
  });
  final String title;
  final String? subtitle;
  final String id;
  final Object? payload;

  /// The picture of the person, workspace, agent or app found ("" if none).
  final String avatar;
}

/// The results of one section of a search, page by page: of one space (its
/// people, bots, files and messages) or of all of Buddy.
class WorkspaceSearchModel extends ChangeNotifier {
  WorkspaceSearchModel({
    required BuddyService? service,
    required this.section,
    required this.global,
    required this.feed,
    required this.spaceId,
    required this.query,
  }) : _service = service;

  /// Null finds nothing.
  final BuddyService? _service;
  final String section;
  final bool global;
  final bool feed;
  final String spaceId;
  final String query;

  static const pageSize = 24;

  List<SearchHit> items = const [];
  bool loading = true;

  /// Whether another page may follow.
  bool more = true;
  bool _busy = false, _gone = false;
  int _offset = 0;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  Future<void> load() => _read(() {
    items = const [];
    _offset = 0;
    loading = more = true;
  });

  Future<void> loadMore() async {
    if (loading || _busy || !more) return;
    await _read(() {});
  }

  Future<void> _read(VoidCallback begin) async {
    _busy = true;
    begin();
    var page = const <SearchHit>[];
    var full = false;
    try {
      if (_service != null) page = await _fetchPage(_offset);
      full = page.length >= pageSize;
    } catch (_) {
      // Nothing more is found than what is shown.
    }
    if (_gone) return;
    items = [...items, ...page];
    _offset += page.length;
    more = full;
    loading = _busy = false;
    notifyListeners();
  }

  /// Fetches one page of results for the active tab + scope.
  Future<List<SearchHit>> _fetchPage(int offset) async {
    if (feed) return _fetchFeedPage(offset);
    return _fetchTitles(offset);
  }

  /// The feed's search: everything is the server's own search.
  Future<List<SearchHit>> _fetchFeedPage(
    int offset,
  ) async {
    final q = query.trim();
    switch (section) {
      case 'Users':
        final users = await _service!.searchUsers(
          q,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final u in users)
            SearchHit(
              u.handle,
              id: u.id,
              subtitle: '@${u.handle}',
              avatar: u.avatar,
            ),
        ];
      case 'Spaces':
        final spaces = await _service!.searchSpaces(
          q,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final sp in spaces)
            SearchHit(
              '${sp['name'] ?? ''}',
              id: '${sp['id'] ?? ''}',
              subtitle: [
                if ('${sp['description'] ?? ''}'.isNotEmpty)
                  '${sp['description']}',
                sp['member'] == false ? appL10n.publicSpace : appL10n.yourSpace,
              ].join(' · '),
              payload: sp,
              avatar: '${sp['avatar'] ?? ''}',
            ),
        ];
      case 'Posts':
        final posts = await _service!.searchPosts(
          q,
          following: true,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final p in posts)
            SearchHit(
              _firstLine(p.body),
              id: p.id,
              subtitle: _afterFirstLine(p.body),
              payload: p,
            ),
        ];
      case 'Chats':
        // The chat list is not paged: one page holds every match.
        if (offset > 0) return const [];
        final chats = await _service!.fetchChats(kind: 'direct', query: q);
        return [
          for (final c in chats)
            SearchHit(
              c.title,
              id: c.spaceId,
              subtitle: c.lastBody.isEmpty
                  ? appL10n.directChat
                  : markupPreview(c.lastBody),
              payload: c,
              avatar: c.peer?.avatar ?? '',
            ),
        ];
      case 'Agents':
      case 'Apps':
        final listings = await _service!.fetchMarket(
          type: section == 'Apps' ? 'tool' : 'agent',
          query: q,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final l in listings)
            SearchHit(
              l.name,
              id: l.botId,
              subtitle: l.description.isEmpty
                  ? appL10n.inTheMarket(l.kindLabel)
                  : l.description,
              payload: l,
              avatar: l.avatar,
            ),
        ];
      default:
        return const [];
    }
  }

  /// A post's text after its first line, for the card's blurb.
  static String _afterFirstLine(String body) {
    final rest = body.trim().split('\n').skip(1).join(' ').trim();
    return rest.isEmpty ? appL10n.fromYourFollowingFeed : rest;
  }

  static String _firstLine(String body) {
    final line = body
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#>*\-\s]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => appL10n.data('Post'));
    return line.length > 90 ? '${line.substring(0, 90)}…' : line;
  }

  /// One page of results inside a space or across Buddy.
  Future<List<SearchHit>> _fetchTitles(
    int offset,
  ) async {
    final q = query.trim().toLowerCase();
    final space = spaceId;
    List<SearchHit> titles(Iterable<String> all) => [
      for (final t in all) SearchHit(t),
    ];
    switch (section) {
      case 'Users':
        if (global) {
          final users = await _service!.searchUsers(
            q,
            limit: pageSize,
            offset: offset,
          );
          return [
            for (final u in users) SearchHit(u.handle, avatar: u.avatar),
          ];
        }
        if (space.isEmpty) return const [];
        final mems = await _service!.fetchSpaceMembers(
          space,
          kind: 'user',
          limit: pageSize,
          offset: offset,
        );
        return [
              for (final m in mems)
                SearchHit(
                  (m['handle'] as String?) ?? (m['member_id'] as String? ?? ''),
                  avatar: '${m['avatar'] ?? ''}',
                ),
            ]
            .where(
              (h) => h.title.isNotEmpty && h.title.toLowerCase().contains(q),
            )
            .toList();
      case 'Agents':
      case 'Apps':
        final isTool = section == 'Apps';
        if (global) {
          final kinds = isTool ? 'tool' : 'agent';
          final bots = await _service!.searchBots(
            q,
            kind: kinds,
            limit: pageSize,
            offset: offset,
          );
          return [
                for (final b in bots)
                  SearchHit(
                    b['name'] as String? ?? '',
                    avatar: '${b['avatar'] ?? ''}',
                  ),
              ]
              .where(
                (h) => h.title.isNotEmpty && h.title.toLowerCase().contains(q),
              )
              .toList();
        }
        if (space.isEmpty) return const [];
        final sb = await _service!.fetchSpaceBots(space);
        return sb
            .where((b) => isTool ? (b.isTool && !b.isSandbox) : b.isAgent)
            .where((b) => b.name.toLowerCase().contains(q))
            .skip(offset)
            .take(pageSize)
            .map((b) => SearchHit(b.name, avatar: b.avatar))
            .toList();
      case 'Workspaces':
        if (!global) return const [];
        final spaces = await _service!.searchSpaces(
          q,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final s in spaces)
            SearchHit(
              s['name'] as String? ?? '',
              avatar: '${s['avatar'] ?? ''}',
            ),
        ];
      case 'Posts':
        if (!global) return const [];
        final posts = await _service!.searchPosts(
          q,
          limit: pageSize,
          offset: offset,
        );
        return [
          for (final p in posts)
            SearchHit(_firstLine(p.body), id: p.id, payload: p),
        ];
      case 'Messages':
        if (space.isEmpty) return const [];
        final msgs = await _service!.searchSpaceMessages(
          space,
          query: q,
          limit: pageSize,
          offset: offset,
        );
        return titles(
          msgs
              .map((m) => m['body'] as String? ?? '')
              .where((n) => n.isNotEmpty),
        );
      case 'Media':
      case 'Documents':
      case 'Links':
      case 'GIFs':
        if (space.isEmpty) return const [];
        final files = await _service!.fetchFiles(
          space,
          limit: pageSize,
          offset: offset,
        );
        // Each file shows as its own card: a player, a picture, a link or
        // a document.
        return [
          for (final f in files)
            if (_fileMatchesSection(f, section))
              SearchHit(
                f['name'] as String? ?? 'file',
                id: '${f['file_id'] ?? f['id'] ?? ''}',
                payload: UploadedFile.fromJson(f),
              ),
        ].where((h) => h.title.toLowerCase().contains(q)).toList();
      default:
        return const [];
    }
  }

  static bool _fileMatchesSection(Map<String, dynamic> file, String section) {
    final mime = (file['mime'] as String? ?? '').toLowerCase();
    switch (section) {
      case 'Media':
        return (mime.startsWith('image/') && mime != 'image/gif') ||
            mime.startsWith('video/') ||
            mime.startsWith('audio/');
      case 'Documents':
        return mime.contains('pdf') ||
            mime.contains('text') ||
            mime.contains('markdown') ||
            mime.contains('doc');
      case 'Links':
        return mime.contains('html') || mime.contains('url');
      case 'GIFs':
        return mime == 'image/gif';
      default:
        return true;
    }
  }
}
