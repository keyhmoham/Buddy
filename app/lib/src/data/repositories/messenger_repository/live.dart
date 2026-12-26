part of '../messenger_repository.dart';

/// The live feed, and polling while there is none.
mixin _MessengerLive on _MessengerBase {
  /// Follows changes for as long as at least one screen wants them: each screen
  /// that does calls this once and [releaseLive] when it goes away, and the
  /// stream or poll stops with the last of them.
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
    _chatPoll?.cancel();
    _messagePoll?.cancel();
    _retry?.cancel();
    _liveSubscribed = null;
  }

  /// Follows one chat closely (the one on screen).
  void watch(String? chatId) {
    _watching = chatId;
    _messagePoll?.cancel();
    if (chatId != null && _liveSubscribed == false) {
      _messagePoll = ActiveTimer.periodic(messagePollEvery, (_) => _syncMessages(chatId));
    }
  }

  void _connect() {
    if (!_liveOn || _disposed) return;
    final Stream<GatewayEvent> stream;
    try {
      stream = api.events();
    } on UnsupportedError {
      _startPolling();
      return;
    }
    _liveSubscribed = true;
    _live = stream.listen(
      (e) {
        _failures = 0;
        _apply(e);
      },
      onError: (Object e, StackTrace _) {
        if (e is UnsupportedError) {
          _startPolling();
        } else {
          _reconnectLater();
        }
      },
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

  void _startPolling() {
    _liveSubscribed = false;
    _live = null;
    _chatPoll?.cancel();
    _chatPoll = ActiveTimer.periodic(pollEvery, (_) => refreshChats());
    watch(_watching);
  }

  /// Applies one event of the stream. Public so tests can feed events.
  @visibleForTesting
  void applyEvent(GatewayEvent e) => _apply(e);

  void _apply(GatewayEvent e) {
    switch (e.type) {
      case 'snapshot':
        chats = _sorted(_reconcile(e.snapshot ?? const []));
      case 'chat':
        final c = e.chat;
        if (c != null) chats = _sorted([for (final x in chats) if (x.id != c.id) x, c]);
      case 'chat_remove':
        chats = [for (final c in chats) if (c.id != e.chatId) c];
        _gone.add(e.chatId);
        _messages.remove(e.chatId);
        _echoes.remove(e.chatId);
      case 'message' || 'message_update':
        final m = e.message;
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
          if (e.state == 'idle') unawaited(refreshChats());
        }
      case 'history':
        // The network brought older messages of a chat after it was shown (WhatsApp reads them from the phone).
        if (_watching == e.chatId || _messages.containsKey(e.chatId)) unawaited(_syncMessages(e.chatId));
      case 'read_self':
        // The chat was read on another device of the person.
        final c = chat(e.chatId);
        if (c != null && c.unread > 0) chats = [for (final x in chats) x.id == c.id ? x.copyWith(unread: 0) : x];
      case 'avatar':
        // A chat's picture landed after the list was sent.
        unawaited(refreshChats());
      case 'bridge':
        // A login came up or went down: the accounts (and so the badges) have changed.
        unawaited(refreshPlatforms());
      case 'typing':
        _setTyping(e.chatId, e.typing);
    }
    _notify();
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
