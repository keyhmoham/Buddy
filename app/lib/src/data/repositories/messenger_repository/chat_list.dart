part of '../messenger_repository.dart';

/// The order of the list: the pinned chats first, the one pinned last on top, then whoever spoke last. The id ends every
/// tie, so two chats never swap places when the list is read again.
int _inOrder(BridgedChat a, BridgedChat b) {
  if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
  var by = a.pinned ? b.pinnedAt.compareTo(a.pinnedAt) : 0;
  if (by == 0) by = b.activityAt.compareTo(a.activityAt);
  if (by == 0) by = a.title.compareTo(b.title);
  return by == 0 ? a.id.compareTo(b.id) : by;
}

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
      _take(kept, DateTime.fromMillisecondsSinceEpoch(0));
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
    final ids = connectedIds;
    if (platforms.isNotEmpty && _known.any((c) => c.platform.isNotEmpty && !ids.contains(c.platform))) {
      _known = [
        for (final c in _known)
          if (c.platform.isEmpty || ids.contains(c.platform)) c,
      ];
      _chatsChanged();
    }
    for (final id in connected) {
      if (!_synced.contains(id)) unawaited(syncPlatform(id));
    }
  }

  /// Takes a whole list that was asked for at [asked].
  ///
  /// What a chat said by itself since then ([_heard]) stays: the list is older than that. And a list read while a network is
  /// syncing or reconnecting can be short or empty for a moment, so a chat that is missing from it stays on screen while its
  /// network has an account and is still syncing, or when the read has no chat of that network at all (a whole network never
  /// vanishes in one read: that is a read in the middle of a sync). One missing from a network that otherwise answered goes.
  @override
  void _take(List<BridgedChat> fresh, DateTime asked) {
    onRead?.call({for (final c in fresh) c.id: c.readMark});
    bool since(DateTime? at) => at != null && at.isAfter(asked);
    // What is there before the first answer is of the last visit: an event about a chat then does not make the rest of its
    // copy new. The answer is taken whole, and read again if something was said meanwhile.
    bool heard(BridgedChat c) => _chatsFresh && since(_heard[c.id]);
    if (!_chatsFresh && _heard.values.any(since)) unawaited(refreshChats());
    final held = {for (final c in _known) c.id: c};
    final platforms = {for (final c in fresh) c.platform};
    final connected = connectedIds;
    final taken = [
      for (final c in fresh)
        if (!since(_gone[c.id])) heard(c) ? _brought(held.remove(c.id), c) : c,
    ];
    for (final c in taken) {
      held.remove(c.id);
      _gone.remove(c.id);
    }
    _known = [
      ...taken,
      for (final c in held.values)
        if (heard(c) ||
            (!_gone.containsKey(c.id) &&
                connected.contains(c.platform) &&
                (isSyncing(c.platform) || !platforms.contains(c.platform))))
          c,
    ];
    // Lists can cross on their way; none is on it this long.
    final old = asked.subtract(const Duration(minutes: 2));
    _heard.removeWhere((_, at) => at.isBefore(old));
    _showChats();
  }

  /// The [fresh] copy of a chat of which events said more since it was asked for.
  static BridgedChat _brought(BridgedChat? known, BridgedChat fresh) => known == null
      ? fresh
      : known.cleared
      ? known
      : fresh.copyWith(
          pinned: known.pinned,
          pinnedAt: known.pinnedAt,
          muted: known.muted,
          unread: known.unread,
          last: known.last,
          activityAt: known.activityAt,
          disappearAfter: known.disappearAfter,
        );

  /// Changes the node's copy of a chat as the node itself said or agreed.
  @override
  void _change(String chatId, BridgedChat Function(BridgedChat known) change) {
    _heard[chatId] = DateTime.now();
    _known = [for (final c in _known) c.id == chatId ? change(c) : c];
  }

  @override
  void _showChats() => chats = [for (final c in _known) _shown(c)]..sort(_inOrder);

  /// A chat as the list shows it: with what the person asked for, and with a message still on its way as its newest.
  BridgedChat _shown(BridgedChat c) {
    final pin = _pins[c.id], muted = _mutes[c.id], read = _reads[c.id], timer = _timers[c.id];
    final sending = _echoes[c.id]?.lastOrNull?.message;
    final said = _lastShown(c), last = sending != null && sending.ts >= (said?.ts ?? 0) ? sending : said;
    if (pin == null && muted == null && read == null && timer == null && identical(last, c.last)) return c;
    return c.copyWith(
      pinned: pin == null ? null : pin > 0,
      pinnedAt: pin,
      muted: muted,
      unread: read?.leaves(c),
      disappearAfter: timer,
      last: last,
      activityAt: last == null || last.id == c.last?.id
          ? null
          : last == sending
          ? max(last.ts, c.activityAt)
          : last.ts,
    );
  }

  /// Forgets what was read of a chat.
  void _forget(String chatId) {
    _messages.remove(chatId);
    _echoes.remove(chatId);
    _older.remove(chatId);
  }

  /// A chat that is no longer the person's.
  @override
  void _drop(String chatId) {
    _gone[chatId] = DateTime.now();
    _forget(chatId);
    _known = [
      for (final c in _known)
        if (c.id != chatId) c,
    ];
    _showChats();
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
        final asked = DateTime.now();
        _take(await api.chats(), asked);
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

  /// The chat with this id, which is read by itself when the list has not
  /// brought it: a chat with nothing in it yet is in no list. Null when the
  /// person has none.
  Future<BridgedChat?> find(String id) async {
    if (id.isEmpty) return null;
    if (chat(id) case final known?) return known;
    await refreshChats();
    if (chat(id) case final listed?) return listed;
    final read = await api.chat(id);
    if (read != null) visit(Visit(read));
    return read;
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
    await _timers.ask(
      chatId,
      seconds,
      send: (seconds) => api.setDisappear(chatId, seconds),
      agreed: (seconds) => _change(chatId, (c) => c.copyWith(disappearAfter: seconds)),
    );
    unawaited(refreshChats());
  }

  /// Leaves a group. The chat is gone from the list as soon as the network let the person go.
  Future<GroupOutcome> leaveGroup(String chatId) async {
    final out = await api.leaveGroup(chatId);
    if (out.ok) {
      _drop(chatId);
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
    _change(chatId, (_) => updated);
    _chatsChanged();
  }

  /// Clears a chat for the person only. The node asks the network first (it empties the chat, or deletes the conversation from the
  /// person's side, where the network can); otherwise it hides what the chat held. Either way the chat shows nothing it held,
  /// falls to the end of the list, and, where the network dropped it, leaves the list until someone writes again.
  Future<ChatClearResult> clearChat(String chatId) async {
    final r = await api.clearChat(chatId);
    if (r.removed) {
      _drop(chatId);
    } else {
      _forget(chatId);
      _change(chatId, (_) => r.chat);
    }
    _chatsChanged();
    return r;
  }

  /// Pins a chat to the top of the list, or lets it go. Like [mute] it shows at once, and shows the node's word again when
  /// the node refuses, which this throws.
  Future<void> pin(String chatId, {required bool on}) => _pins.ask(
    chatId,
    on ? DateTime.now().millisecondsSinceEpoch : 0,
    send: (at) => api.setChatPrefs(chatId, pinned: at > 0),
    agreed: (at) => _change(chatId, (c) => c.copyWith(pinned: at > 0, pinnedAt: at)),
  );

  /// Turns the notifications of a chat off or on.
  Future<void> mute(String chatId, {required bool on}) => _mutes.ask(
    chatId,
    on,
    send: (on) => api.setChatPrefs(chatId, muted: on),
    agreed: (on) => _change(chatId, (c) => c.copyWith(muted: on)),
  );

  /// Has the list know the newest message that was read of a chat: some networks are late to say back what was sent. Nothing
  /// is counted as unread.
  @override
  void _showNewestInList(String chatId) {
    final newest = _messages[chatId]?.where((m) => !m.redacted).lastOrNull;
    final known = _known.where((c) => c.id == chatId).firstOrNull;
    if (newest == null || known == null) return;
    final last = known.last;
    final gone = last?.redacted ?? false;
    if (last != null && !gone && newest.ts < last.ts) return;
    _change(chatId, (c) => c.copyWith(last: newest, activityAt: gone ? newest.ts : max(newest.ts, c.activityAt)));
    _showChats();
  }

  /// Brings the list up to date with a message that just arrived or changed ([_deleted] does it for one that is gone). A
  /// chat the list does not have is read.
  @override
  void _noteInList(BridgedMessage m, {required bool isNew}) {
    final known = _known.where((c) => c.id == m.chatId).firstOrNull;
    if (known == null) {
      if (isNew) unawaited(refreshChats());
      return;
    }
    final last = known.last;
    if (last != null && last.id == m.id) {
      // The newest message was edited or reacted to.
      _change(m.chatId, (c) => c.copyWith(last: _over(last, m)));
    } else if (isNew && (last == null || m.ts >= last.ts)) {
      final unread = !m.sender.me && _watching != m.chatId;
      if (unread) _reads[m.chatId]?.since++;
      _change(
        m.chatId,
        (c) => c.copyWith(last: m, activityAt: max(m.ts, c.activityAt), unread: unread ? c.unread + 1 : c.unread),
      );
    } else {
      // An older message (history arriving) changes nothing in the list.
      return;
    }
    _showChats();
  }
}
