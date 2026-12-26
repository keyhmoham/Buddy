part of '../messenger_panel.dart';

/// Repository events arrive in bursts (a sync lands hundreds of chat events): the first redraws
/// at once, the rest are folded into one redraw per [_repoWindow].
const _repoWindow = Duration(milliseconds: 150);

/// Loading.
mixin _ChatListLoading on _ChatListBase {
  @override
  ChatSummary _summaryOf(BridgedChat c) => _summaries[c] ??= summaryOfBridged(
    c,
    imageUrl: widget.dependencies.messengerApi?.mediaUrlNow(c.avatar) ?? '',
  );

  /// The agent record behind a direct chat, when this account owns it.
  @override
  Bot? _agentFor(ChatSummary chat) {
    final peer = chat.peer;
    if (peer == null || !peer.isAgent) return null;
    if (peer.botId.isNotEmpty) {
      final byBot = _agents[peer.botId];
      if (byBot != null) return byBot;
    }
    return _agents[peer.id];
  }

  /// What the list reads from the messenger repository. A typing dot or a message of an open chat
  /// changes nothing here, so such events no longer rebuild the list.
  int _repoSig() {
    final repo = widget.dependencies.messengers;
    if (repo == null) return 0;
    return Object.hash(
      identityHashCode(repo.chats),
      repo.available,
      repo.hasAccounts,
      repo.anySyncing,
      Object.hashAllUnordered(repo.connectedIds),
      Object.hashAll([
        for (final e in repo.syncState.entries)
          Object.hash(e.key, e.value.chats, e.value.syncing),
      ]),
    );
  }

  void _messengersChanged() {
    if (!mounted) return;
    if (_repoTimer != null) {
      _repoDirty = true;
      return;
    }
    final sig = _repoSig();
    if (sig == _lastRepoSig) return;
    _lastRepoSig = sig;
    setState(() {});
    _repoTimer = Timer(_repoWindow, () {
      _repoTimer = null;
      if (_repoDirty && mounted) {
        _repoDirty = false;
        _messengersChanged();
      }
    });
  }

  void _searchChanged() {
    _queryTimer?.cancel();
    _queryTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      final next = _search.text.trim().toLowerCase();
      if (next != _query) setState(() => _query = next);
    });
    // The clear button follows every keystroke; the list itself waits.
    setState(() {});
  }

  /// The lists of the last visit (offline cache), shown before the node answers. Only while nothing live has
  /// arrived: a cached list never replaces a fresh one.
  Future<void> _showCached() async {
    try {
      final results = await Future.wait<Object>([
        _service.fromCache(() => _service.fetchChats()),
        _service
            .fromCache(() => _service.fetchProjectChats())
            .catchError((_) => const <ChatSummary>[]),
        _service
            .fromCache(() => _service.fetchBots(limit: 200))
            .catchError((_) => const <Bot>[]),
      ]);
      if (!mounted || !_loading) return;
      final agents = <String, Bot>{};
      for (final bot in results[2] as List<Bot>) {
        if (!bot.isAgent) continue;
        if (bot.id.isNotEmpty) agents[bot.id] = bot;
        if (bot.accountId.isNotEmpty) agents[bot.accountId] = bot;
      }
      setState(() {
        _nativeGen++;
        _native = [
          ...(results[0] as List<ChatSummary>),
          ...(results[1] as List<ChatSummary>),
        ];
        _agents = agents;
        _loading = false;
      });
    } catch (_) {
      // Nothing cached yet: the list waits for the node as before.
    }
  }

  @override
  Future<void> _load({bool force = false}) async {
    if (_refreshing) {
      if (force) _loadAgain = true;
      return;
    }
    _refreshing = true;
    try {
      // Expo: Personal = users.dm_threads (minus saved); Rooms = spaces.space_list.
      final results = await Future.wait<Object>([
        _service.fetchChats(),
        _service.fetchProjectChats(),
        _service.fetchBots(limit: 200).catchError((_) => const <Bot>[]),
        _service
            .notifyPrefs()
            .then<Object>((p) => p)
            .catchError((_) => const <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final bots = results[2] as List<Bot>;
      final agents = <String, Bot>{};
      for (final bot in bots) {
        if (!bot.isAgent) continue;
        if (bot.id.isNotEmpty) agents[bot.id] = bot;
        if (bot.accountId.isNotEmpty) agents[bot.accountId] = bot;
      }
      // What the person muted is kept apart from the chats (users.notify_prefs): rooms by their id, direct chats by the
      // other account's id.
      final prefs = results[3] as Map;
      final mutedSpaces = {
        for (final id in (prefs['muted_spaces'] as List? ?? const [])) '$id',
      };
      final mutedPeers = {
        for (final id in (prefs['muted_peers'] as List? ?? const [])) '$id',
      };
      final fresh = [
        for (final c in [
          ...(results[0] as List<ChatSummary>),
          ...(results[1] as List<ChatSummary>),
        ])
          (c.direct
                  ? mutedPeers.contains(c.peer?.id ?? '')
                  : mutedSpaces.contains(c.spaceId))
              ? c.copyWith(muted: true)
              : c,
      ];
      final sig = Object.hash(
        Object.hashAll(fresh.map((c) => c.signature)),
        Object.hashAll(agents.keys),
      );
      // Same answer as the last poll: nothing to redraw.
      if (sig != _nativeSig || _loading || _error != null) {
        _nativeSig = sig;
        setState(() {
          _nativeGen++;
          _native = fresh;
          _agents = agents;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // Keep showing what loaded before; only an empty list shows the error.
        if (_native.isEmpty) _error = '$e';
      });
    } finally {
      _refreshing = false;
    }
    if (_loadAgain && mounted) {
      _loadAgain = false;
      unawaited(_load());
    }
    unawaited(widget.dependencies.messengers?.refreshChats());
    try {
      final requests = await _service.fetchPendingRequests();
      if (mounted && requests.length != _requests) {
        setState(() => _requests = requests.length);
      }
    } catch (_) {}
  }
}
