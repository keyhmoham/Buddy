part of '../messenger_repository.dart';

List<BridgedChat> _sorted(List<BridgedChat> list) => [...list]
  ..sort(
    (a, b) => a.pinned != b.pinned
        ? (a.pinned ? -1 : 1)
        : b.activityAt != a.activityAt
        ? b.activityAt.compareTo(a.activityAt)
        : a.title.compareTo(b.title),
  );

/// The connected networks and the list of their chats.
mixin _MessengerChatList on _MessengerBase {
  /// Whether a network's chat list is still filling.
  bool isSyncing(String platform) => syncState[platform]?.syncing ?? _syncRunning.contains(platform);

  /// Whether any network's chat list is still filling.
  bool get anySyncing => syncState.values.any((s) => s.syncing) || _syncRunning.isNotEmpty;

  Future<void> _showCachedChats() async {
    final reads = api;
    if (reads is! CachedMessengerReads) return;
    try {
      final kept = await (reads as CachedMessengerReads).cachedChats();
      // Only until the first real answer: a cached list never replaces a live one.
      if (kept == null || kept.isEmpty || _disposed || _chatsFresh) return;
      chats = _sorted(_reconcile(kept));
      _notify();
    } catch (_) {}
  }

  /// Syncs a network's chat list whenever its plugin is loaded: a connected messenger's plugin
  /// coming up is the moment its chats are read into the Chats tab.
  void attachPlugins(ChatSyncPlugins plugins) {
    _plugins?.changes.removeListener(_pluginsChanged);
    _plugins = plugins;
    plugins.changes.addListener(_pluginsChanged);
  }

  void _pluginsChanged() {
    final plugins = _plugins;
    if (_disposed || available != true || plugins == null) return;
    for (final p in connectedPlatforms) {
      if (plugins.loadedFor(p.id)) unawaited(syncPlatform(p.id));
    }
  }

  /// Reads a connected network's chat list into the Chats tab and follows it until no more chats
  /// are arriving. Returns the last state the gateway reported (null when one is already running,
  /// or the network could not be asked).
  Future<PlatformSync?> syncPlatform(String platform) async {
    if (_disposed || available != true || !_syncRunning.add(platform)) return null;
    _notify();
    PlatformSync? last;
    try {
      for (var i = 0; i < syncTries && !_disposed; i++) {
        try {
          last = await api.syncPlatform(platform);
        } on GatewayException catch (e) {
          error = e.message;
          break;
        }
        syncState[platform] = last;
        _synced.add(platform);
        await refreshChats();
        if (!last.syncing) break;
        await _untilSettled(platform);
        // The feed said so: nothing to ask.
        if (syncState[platform] case final now? when !now.syncing) {
          last = now;
          break;
        }
      }
    } finally {
      _syncRunning.remove(platform);
      _notify();
    }
    return last;
  }

  /// Until the feed says that the chats of [platform] have arrived, or [syncEvery] has passed.
  Future<void> _untilSettled(String platform) {
    final settled = _settled[platform] = Completer<void>();
    final timer = Timer(syncEvery, () {
      if (!settled.isCompleted) settled.complete();
    });
    return settled.future.whenComplete(timer.cancel);
  }

  List<MessengerPlatform> get connectedPlatforms => [
    for (final p in platforms)
      if (p.logins.isNotEmpty) p,
  ];

  /// Whether at least one network has an account (so there is something to read).
  bool get hasAccounts => connectedPlatforms.isNotEmpty || devicePlatforms.any((p) => p.logins.isNotEmpty);

  @override
  Future<void> refreshPlatforms() async {
    _platformsAt = DateTime.now();
    try {
      final all = await api.platforms();
      platforms = [
        for (final p in all)
          if (!p.onDevice) p,
      ];
      devicePlatforms = [
        for (final p in all)
          if (p.onDevice) p,
      ];
      error = null;
    } on GatewayException catch (e) {
      error = e.message;
    }
    _notify();
    // A network that has just been connected (a login finished, or the app opened with one) has its
    // chat list read in; one that was disconnected is forgotten, so connecting it again reads it again.
    final connected = {for (final p in connectedPlatforms) p.id};
    _synced.removeWhere((id) => !connected.contains(id));
    syncState.removeWhere((id, _) => !connected.contains(id));
    if (platforms.isNotEmpty && chats.any((c) => c.platform.isNotEmpty && !connectedIds.contains(c.platform))) {
      chats = [
        for (final c in chats)
          if (c.platform.isEmpty || connectedIds.contains(c.platform)) c,
      ];
      _notify();
    }
    for (final id in connected) {
      if (!_synced.contains(id)) unawaited(syncPlatform(id));
    }
  }

  /// A list read while a network is syncing or reconnecting can be short or empty for a moment. A chat that is missing from
  /// it stays on screen while its network has an account and is still syncing, or when the read has no chat of that network at
  /// all (a whole network never vanishes in one read: that is a read in the middle of a sync). A chat that was removed
  /// ([_gone]), or one missing from a network that otherwise answered, goes.
  @override
  List<BridgedChat> _reconcile(List<BridgedChat> fresh) {
    if (chats.isEmpty) return fresh;
    final have = {for (final c in fresh) c.id};
    final seen = {for (final c in fresh) c.platform};
    final connected = connectedIds;
    final kept = [
      for (final old in chats)
        if (!have.contains(old.id) &&
            !_gone.contains(old.id) &&
            connected.contains(old.platform) &&
            (isSyncing(old.platform) || !seen.contains(old.platform)))
          old,
    ];
    return kept.isEmpty ? fresh : [...fresh, ...kept];
  }

  /// Reads the chat list. Asked again while a read is under way (a sync's burst of avatar and idle events does this dozens of
  /// times), it does not start another: it makes one more read after the current one, which covers every ask made meanwhile.
  @override
  Future<void> refreshChats() {
    final running = _chatsRead;
    if (running != null) {
      _chatsAgain = true;
      return running;
    }
    return _chatsRead = _readChats().whenComplete(() {
      _chatsRead = null;
    });
  }

  Future<void> _readChats() async {
    do {
      _chatsAgain = false;
      loadingChats = true;
      _notify();
      try {
        chats = _sorted(_reconcile(await api.chats()));
        _chatsFresh = true;
        error = null;
      } on GatewayException catch (e) {
        error = e.message;
      } finally {
        loadingChats = false;
        _notify();
      }
    } while (_chatsAgain && !_disposed);
    _refreshPlatformsIfStale();
  }

  /// The ids of the networks with an account, as the last [refreshPlatforms] saw them.
  Set<String> get connectedIds => {
    for (final p in connectedPlatforms) p.id,
    for (final p in devicePlatforms)
      if (p.logins.isNotEmpty) p.id,
  };

  /// Chats and accounts are read separately, so the chats can name a network the account list has
  /// not caught up with (an on-device engine that started after the first read, a bridge that was
  /// still coming up, a login made elsewhere). The badge row hides a network with no account, so a
  /// stale list made a network's badge vanish while its chats showed. Reads the accounts again,
  /// at most once every 20 seconds, when a chat names a network not in the list.
  void _refreshPlatformsIfStale() {
    if (_disposed || available != true) return;
    final known = connectedIds;
    if (chats.every((c) => c.platform.isEmpty || known.contains(c.platform))) return;
    final at = _platformsAt;
    if (at != null && DateTime.now().difference(at) < const Duration(seconds: 20)) return;
    unawaited(refreshPlatforms());
  }

  @override
  BridgedChat? chat(String id) {
    for (final c in chats) {
      if (c.id == id) return c;
    }
    return _visited[id]?.chat;
  }

  /// Reads what only a single read of the chat has (a bot's commands), once per chat and only where the network has bots.
  @override
  Future<void> loadChatInfo(String chatId) async {
    final c = chat(chatId);
    if (c == null || !c.caps.buttons || c.kind != 'dm' || !_botAsked.add(chatId)) return;
    try {
      final full = await api.chat(chatId);
      final bot = full?.bot;
      if (bot != null && !bot.isEmpty) {
        _bots[chatId] = bot;
        _notify();
      }
    } catch (_) {
      _botAsked.remove(chatId); // asked again next time the chat is opened
    }
  }

  Future<void> setDisappear(String chatId, int seconds) async {
    final before = chat(chatId)?.disappearAfter ?? 0;
    await _optimisticChat(
      chatId,
      (c) => c.copyWith(disappearAfter: seconds),
      (c) => c.copyWith(disappearAfter: before),
      () => api.setDisappear(chatId, seconds),
    );
    unawaited(refreshChats());
  }

  /// Leaves a group. The chat is gone from the list as soon as the network let the person go.
  Future<GroupOutcome> leaveGroup(String chatId) async {
    final out = await api.leaveGroup(chatId);
    if (out.ok) {
      chats = [
        for (final c in chats)
          if (c.id != chatId) c,
      ];
      _gone.add(chatId);
      _messages.remove(chatId);
      _echoes.remove(chatId);
      _notify();
    }
    return out;
  }

  /// Opens a group the person just made: the chats are read again so it is in the list.
  Future<BridgedChat?> openCreated(NewGroup g) async {
    for (var i = 0; i < 6; i++) {
      await refreshChats();
      final c = chat(g.chatId);
      if (c != null) return c;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return null;
  }

  Future<void> setAgentAccess(String chatId, bool allow) async {
    final updated = await api.setAgentAccess(chatId, allow);
    chats = _sorted([for (final c in chats) c.id == chatId ? updated : c]);
    _notify();
  }

  /// Clears a chat for the person only. The node asks the network first (it empties the chat, or deletes the conversation from the
  /// person's side, where the network can); otherwise it hides what the chat held. Either way the chat shows nothing it held,
  /// falls to the end of the list, and, where the network dropped it, leaves the list until someone writes again.
  Future<ChatClearResult> clearChat(String chatId) async {
    final r = await api.clearChat(chatId);
    _messages.remove(chatId);
    _echoes.remove(chatId);
    _older.remove(chatId);
    if (r.removed) {
      chats = [
        for (final c in chats)
          if (c.id != chatId) c,
      ];
      _gone.add(chatId);
    } else {
      chats = _sorted([for (final c in chats) c.id == chatId ? r.chat : c]);
    }
    _notify();
    return r;
  }

  /// Pin, mute or clear a chat (the person's own view of it).
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted, bool clear = false}) async {
    // A pin or a mute shows at once (the chat moves, the bell crosses); it goes back if the node refuses.
    final before = chat(chatId);
    final BridgedChat updated;
    if (clear || before == null) {
      updated = await api.setChatPrefs(chatId, pinned: pinned, muted: muted, clear: clear);
    } else {
      updated = await _optimisticChat(
        chatId,
        (c) => c.copyWith(pinned: pinned, muted: muted),
        (c) => c.copyWith(pinned: before.pinned, muted: before.muted),
        () => api.setChatPrefs(chatId, pinned: pinned, muted: muted),
      );
    }
    chats = _sorted([for (final c in chats) c.id == chatId ? updated : c]);
    if (clear) {
      _messages.remove(chatId);
      _echoes.remove(chatId);
      _older.remove(chatId);
    }
    _notify();
  }

  /// Brings the chat list up to date with a message that just arrived (or changed). A chat the list does not have yet is read.
  /// Shows the newest message of a chat in the list, whatever put it there: a message the person is sending (shown before the
  /// network answers), its confirmed copy, one an agent wrote. The list used to wait for the network to say it back, which some
  /// do late. Nothing is counted as unread.
  @override
  void _showNewestInList(String chatId) {
    final i = chats.indexWhere((c) => c.id == chatId);
    if (i < 0) return;
    final shown = messagesOf(chatId);
    if (shown.isEmpty) return;
    final newest = shown.reduce((a, b) => b.ts >= a.ts ? b : a);
    final c = chats[i];
    final last = c.last;
    if (last != null && (newest.id == last.id || (newest.ts < last.ts && !last.id.startsWith('pending-')))) return;
    chats = _sorted([
      for (final x in chats)
        x.id == chatId ? x.copyWith(last: newest, activityAt: newest.ts > c.activityAt ? newest.ts : c.activityAt) : x,
    ]);
  }

  @override
  void _noteInList(BridgedMessage m, {required bool isNew}) {
    final i = chats.indexWhere((c) => c.id == m.chatId);
    if (i < 0) {
      if (isNew && !_gone.contains(m.chatId)) unawaited(refreshChats());
      return;
    }
    final c = chats[i];
    final last = c.last;
    if (last != null && last.id == m.id) {
      // The newest message was edited, deleted or reacted to.
      chats = [for (final x in chats) x.id == c.id ? x.copyWith(last: m) : x];
      return;
    }
    // An older message (history arriving) changes nothing in the list.
    if (!isNew || (last != null && m.ts < last.ts)) return;
    final unread = !m.sender.me && _watching != c.id ? c.unread + 1 : c.unread;
    chats = _sorted([
      for (final x in chats)
        x.id == c.id ? x.copyWith(last: m, activityAt: m.ts > c.activityAt ? m.ts : c.activityAt, unread: unread) : x,
    ]);
  }
}
