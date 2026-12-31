part of '../messenger_repository.dart';

/// The live feed.
mixin _MessengerLive on _MessengerBase {
  /// Follows changes for as long as at least one screen wants them: each screen
  /// that does calls this once and [releaseLive] when it goes away, and the
  /// stream stops with the last of them.
  void retainLive() {
    _liveUsers++;
    startLive();
  }

  void releaseLive() {
    if (_liveUsers > 0) _liveUsers--;
    if (_liveUsers == 0) stopLive();
  }

  @override
  void startLive() {
    if (_liveOn || available != true) return;
    _liveOn = true;
    _connect();
  }

  @override
  void stopLive() {
    _liveOn = false;
    _live?.cancel();
    _live = null;
    _retry?.cancel();
  }

  /// The chat on screen, or none.
  void watch(String chatId) => _watching = chatId;

  /// The chat's page closed. Another one may have opened just before.
  void unwatch(String chatId) {
    if (_watching == chatId) _watching = null;
  }

  void _connect() {
    if (!_liveOn || _disposed) return;
    _live = api.events().listen(
      (e) {
        _failures = 0;
        _apply(e);
      },
      onError: (Object _) => _reconnectLater(),
      onDone: _reconnectLater,
      cancelOnError: true,
    );
  }

  void _reconnectLater() {
    _live = null;
    if (!_liveOn || _disposed) return;
    _failures++;
    final wait = Duration(seconds: _failures > 5 ? 30 : 1 << _failures);
    _retry?.cancel();
    _retry = Timer(wait, _connect);
  }

  /// Applies one event of the stream. Public so tests can feed events.
  @visibleForTesting
  void applyEvent(GatewayEvent e) => _apply(e);

  void _apply(GatewayEvent e) {
    switch (e.type) {
      case 'snapshot':
        _take(e.snapshot ?? const [], e.askedAt ?? DateTime.now());
        _chatsFresh = true;
      case 'chat':
        if (e.chat case final c?) _noteChat(c);
      case 'chat_prefs':
        if (e.prefs case final p?) {
          _change(e.chatId, (c) => c.copyWith(pinned: p.pinned, pinnedAt: p.pinnedAt, muted: p.muted));
          _showChats();
        }
      case 'chat_remove':
        _drop(e.chatId);
      case 'message' || 'message_update':
        final m = e.message;
        if (m != null && m.redacted) {
          _deleted(m.chatId, m.id);
          break;
        }
        if (m != null && _messages.containsKey(m.chatId)) {
          _messages[m.chatId] = _merge(_messages[m.chatId]!, [m]);
          _settleEchoes(m.chatId);
        }
        // The node's message events carry no chat, so the list is told here: its preview, its place and its badge.
        if (m != null) _noteInList(m, isNew: e.type == 'message');
      case 'sync':
        if (e.platform.isNotEmpty) {
          syncState[e.platform] = PlatformSync(platform: e.platform, chats: e.count, syncing: e.state == 'syncing');
          // A list that has settled is read once more, so nothing that arrived during the burst is missed.
          if (e.state == 'idle') {
            unawaited(refreshChats());
            final settled = _settled.remove(e.platform);
            if (settled?.isCompleted == false) settled!.complete();
          }
        }
      case 'history':
        // The network brought older messages of a chat after it was shown (WhatsApp reads them from the phone).
        if (_watching == e.chatId || _messages.containsKey(e.chatId)) unawaited(_syncMessages(e.chatId));
      case 'read':
        // Others read the chat: only the ticks change, and they follow the mark by themselves.
        if (e.seen.isEmpty) return onRead?.call({e.chatId: e.mark});
        _seen(e.chatId, e.seen);
      case 'read_self':
        // The person read the chat, here or on another device: what is left is what came after.
        _change(e.chatId, (c) => c.copyWith(unread: e.count));
        _showChats();
      case 'avatar':
        // A chat's picture landed after the list was sent.
        unawaited(refreshChats());
      case 'bridge':
        // A login came up or went down: the accounts (and so the badges) have changed.
        unawaited(refreshPlatforms());
        // A network that came back after the node lost it (CONNECTED) may have had news meanwhile.
        if (e.state == 'CONNECTED') unawaited(refreshChats());
      case 'typing':
        _setTyping(e.chatId, e.typing);
    }
    _notify();
  }

  /// A chat the node tells of: a new one, or one that changed. What it leaves out of a chat it does not know the messages
  /// of is no reason to blank the row.
  void _noteChat(BridgedChat c) {
    onRead?.call({c.id: c.readMark});
    final known = _known.where((k) => k.id == c.id).firstOrNull;
    final told = c.last == null && !c.cleared && known?.last != null
        ? c.copyWith(last: known!.last, activityAt: max(c.activityAt, known.activityAt))
        : c;
    _gone.remove(c.id);
    if (known == null) _known = [..._known, told];
    _change(c.id, (_) => told);
    _showChats();
  }

  /// One message of the person's was seen, on a network that tells of single messages.
  void _seen(String chatId, String id) {
    BridgedMessage seen(BridgedMessage m) => m.id == id && !m.seen ? m.copyWith(seen: true) : m;
    if (_messages[chatId] case final held?) _messages[chatId] = [for (final m in held) seen(m)];
    if (_known.any((c) => c.id == chatId && c.last?.id == id)) {
      _change(chatId, (c) => c.copyWith(last: seen(c.last!)));
      _showChats();
    }
  }

  void _setTyping(String chatId, List<String> who) {
    _typingEnds.remove(chatId)?.cancel();
    if (who.isEmpty) {
      _typing.remove(chatId);
      return;
    }
    _typing[chatId] = who;
    _typingEnds[chatId] = Timer(typingTimeout, () {
      _typingEnds.remove(chatId);
      if (_typing.remove(chatId) != null) _notify();
    });
  }

  void _clearTypingTimers() {
    for (final t in _typingEnds.values) {
      t.cancel();
    }
    _typingEnds.clear();
  }
}
