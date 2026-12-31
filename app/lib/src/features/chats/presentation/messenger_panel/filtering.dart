part of '../messenger_panel.dart';

/// What the search, the tabs and the networks leave in the list.
mixin _ChatListFiltering on _ChatListBase {
  /// The filters on offer: All, then each of the others only while it has a chat to show.
  List<ChatFilter> get _filters => [
    ChatFilter.all,
    for (final f in const [ChatFilter.personal, ChatFilter.rooms, ChatFilter.messengers])
      if (_count(f) > 0) f,
  ];

  /// Shows the tab [address] names (see [MessengerPanel.tab]) once it has a
  /// chat to show.
  void _ask(String? address) {
    if (address == null) return;
    final [name, ...rest] = address.split('/');
    _asked = (filter: ChatFilter.values.asNameMap()[name] ?? ChatFilter.all, network: rest.firstOrNull);
  }

  /// The person goes to another tab, or to the chats of one messenger on it.
  @override
  void _pick(ChatFilter filter, [String? network]) {
    setState(() {
      _asked = null;
      _filter = filter;
      _network = network;
    });
    widget.onTab?.call(filter == ChatFilter.all ? '' : [filter.name, ?network].join('/'));
  }

  /// Turns to the tab that was asked for, when [list] has something on it.
  bool _answered(Derived list) {
    final asked = _asked;
    if (asked == null) return false;
    final (:filter, :network) = asked;
    if (filter != ChatFilter.all && (list.counts[filter] ?? 0) == 0) return false;
    if (network != null && !list.badges.any((b) => b.id == network)) return false;
    _asked = null;
    _filter = filter;
    _network = network;
    return true;
  }

  String _filterName(BuildContext context, ChatFilter f) => switch (f) {
    ChatFilter.all => context.l10n.all,
    ChatFilter.personal => context.l10n.personal,
    ChatFilter.rooms => context.l10n.rooms,
    ChatFilter.messengers => context.l10n.messengers,
  };

  @override
  Derived get _d {
    final repo = ref.read(messengersProvider);
    final bridged = (repo == null || repo.available != true) ? null : repo.chats;
    final accounts = repo?.hasAccounts ?? false;
    final connected = _connectedIds;
    final connectedHash = connected == null ? -1 : Object.hashAllUnordered(connected);
    final chats = _chats;
    final cached = _derived;
    if (cached != null &&
        identical(_dChats, chats) &&
        identical(_dBridged, bridged) &&
        _dAccounts == accounts &&
        _dConnected == connectedHash &&
        _dFilter == _filter &&
        _dNetwork == _network &&
        _dQuery == _query &&
        !_answered(cached)) {
      return cached;
    }
    var fresh = _derive(bridged, accounts, connected);
    if (_answered(fresh)) fresh = _derive(bridged, accounts, connected);
    // A tab with no chat left is gone from the bar: the list falls back to All.
    if (_filter != ChatFilter.all && (fresh.counts[_filter] ?? 0) == 0) {
      _filter = ChatFilter.all;
      fresh = _derive(bridged, accounts, connected);
    }
    _derived = fresh;
    _dChats = chats;
    _dBridged = bridged;
    _dAccounts = accounts;
    _dConnected = connectedHash;
    _dFilter = _filter;
    _dNetwork = _network;
    _dQuery = _query;
    // Rows of chats that left the list are not kept.
    final live = {for (final e in fresh.shown) e.cacheKey};
    _rows.removeWhere((key, _) => !live.contains(key));
    return fresh;
  }

  Derived _derive(List<BridgedChat>? bridged, bool accounts, Set<String>? connected) {
    final chats = <ChatSummary>[
      ..._chats.all,
      if (bridged != null)
        for (final c in bridged) _summaryOf(c),
    ];
    final hasMessengers = (bridged != null && bridged.isNotEmpty) || accounts;
    final q = _query;

    var unreadAll = 0, unreadPersonal = 0, unreadRooms = 0;
    final counts = {for (final f in ChatFilter.values) f: 0};
    final countedSpaces = {for (final f in ChatFilter.values) f: <String>{}};
    final directs = <DirectEntry>[];
    final rooms = <SpaceEntry>[];
    final roomsBySpace = <String, SpaceEntry>{};
    for (final chat in chats) {
      unreadAll += chat.unread;
      if (_inFilter(ChatFilter.personal, chat)) unreadPersonal += chat.unread;
      if (_inFilter(ChatFilter.rooms, chat)) unreadRooms += chat.unread;
      if (chat.isTooti || chat.home) continue;
      for (final f in ChatFilter.values) {
        if (!_inFilter(f, chat)) continue;
        if (chat.direct || countedSpaces[f]!.add(chat.spaceId)) {
          counts[f] = counts[f]! + 1;
        }
      }
      if (!_inFilter(_filter, chat)) continue;
      if (!_inNetwork(chat)) continue;
      if (chat.direct) {
        if (_chatMatches(chat, q)) directs.add(DirectEntry(chat));
        continue;
      }
      if (!_chatMatches(chat, q) && !(q.isEmpty || chat.spaceName.toLowerCase().contains(q))) {
        continue;
      }
      final existing = roomsBySpace[chat.spaceId];
      if (existing == null) {
        final entry = SpaceEntry(chat.spaceId)..rooms.add(chat);
        roomsBySpace[chat.spaceId] = entry;
        rooms.add(entry);
      } else {
        existing.rooms.add(chat);
      }
    }
    final entries = <ChatEntry>[...directs, ...rooms]..sort(_newerFirst);
    return Derived(
      chats: chats,
      shown: entries,
      unreadAll: unreadAll,
      unreadPersonal: unreadPersonal,
      unreadRooms: unreadRooms,
      counts: counts,
      badges: networkBadgesOf(chats, connected: connected),
      hasMessengers: hasMessengers,
      noChatItems: !chats.any((c) => !c.isTooti && !c.home),
    );
  }

  bool _inNetwork(ChatSummary chat) {
    final n = _network;
    if (n == null) return true;
    return n == decillionNetwork ? !chat.isBridged : chat.isBridged && canonicalNetwork(chat.network) == n;
  }

  /// Ids of the networks with a login, or null while that is not known.
  Set<String>? get _connectedIds {
    final repo = ref.read(messengersProvider);
    if (repo == null || repo.available != true) return null;
    return repo.connectedIds;
  }

  /// Whether a chat belongs under a filter. Messengers is the one filter that
  /// follows where a chat lives; the others follow what it is, whichever it is on.
  bool _inFilter(ChatFilter f, ChatSummary chat) {
    switch (f) {
      case ChatFilter.all:
        return true;
      case ChatFilter.personal:
        return chat.direct && !chat.isBridged;
      case ChatFilter.rooms:
        return !chat.direct && !chat.isBridged;
      case ChatFilter.messengers:
        return chat.isBridged;
    }
  }

  bool _chatMatches(ChatSummary chat, String q) {
    if (q.isEmpty) return true;
    final hay = _haystacks[chat] ??=
        '${chat.title} ${chat.spaceName} ${chat.roomName} '
                '${chat.peer?.handle ?? ''} ${chat.lastBody}'
            .toLowerCase();
    return hay.contains(q);
  }

  int _newerFirst(ChatEntry a, ChatEntry b) {
    final ap = a.pinnedAt, bp = b.pinnedAt;
    if ((ap != null) != (bp != null)) return ap == null ? 1 : -1;
    var by = ap != null && bp != null ? bp.compareTo(ap) : 0;
    if (by != 0) return by;
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    by = (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch);
    // Two chats that tie never swap places when the list is read again.
    return by != 0 ? by : a.cacheKey.compareTo(b.cacheKey);
  }

  /// How many list rows each filter shows (a project counts once).
  int _count(ChatFilter f) => _d.counts[f] ?? 0;
}
