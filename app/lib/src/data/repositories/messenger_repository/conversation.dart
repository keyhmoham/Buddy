part of '../messenger_repository.dart';

/// How many messages are read back at most to reach one of them: the chat draws all it holds.
const _reach = 10, _reachPage = 100;

/// Folds [incoming] into [current]: a message with a known id replaces the
/// old one (an edit, a reaction), a new one is placed by time.
List<BridgedMessage> _merge(List<BridgedMessage> current, List<BridgedMessage> incoming) {
  final byId = {for (final m in current) m.id: m};
  for (final m in incoming) {
    byId[m.id] = _over(byId[m.id], m);
  }
  return orderMessages(byId.values);
}

/// The messages of an open chat.
mixin _MessengerConversation on _MessengerBase {
  /// What is known of a chat that is only being looked at; null for any other.
  Visit? visitOf(String chatId) => chats.any((c) => c.id == chatId) ? null : _visited[chatId];

  @override
  void visit(Visit v) {
    _visited[v.chat.id] = v;
    _notify();
  }

  /// Ends a visit: what was read of the chat goes with it unless it is one of the person's chats now.
  void endVisit(String chatId) {
    final visit = _visited.remove(chatId);
    if (visit == null || chats.any((c) => c.id == chatId)) return;
    visit.onLeft?.call();
    for (final kept in [_messages, _older, _openErrors, _bots, _goTo]) {
      kept.remove(chatId);
    }
    for (final kept in [_atStart, _opened, _botAsked]) {
      kept.remove(chatId);
    }
  }

  /// What a chat shows: the node's messages, then the person's sends it has not brought back yet.
  /// The commands and menu app of the bot this chat is with; null for a chat that is no bot's (or not read yet).
  BotInfo? botOf(String chatId) => _bots[chatId];

  /// The bot keyboard in force: the newest message that sets or hides one rules, unless it was one-time and the person has
  /// answered since.
  BridgedKeyboard? keyboardOf(String chatId) {
    final ms = messagesOf(chatId);
    for (var i = ms.length - 1; i >= 0; i--) {
      final k = ms[i].keyboard;
      if (k == null) continue;
      if (k.hide || k.rows.isEmpty) return null;
      if (k.oneTime) {
        for (var j = i + 1; j < ms.length; j++) {
          if (ms[j].sender.me) return null;
        }
      }
      return k;
    }
    return null;
  }

  /// Presses a button under a message (or the bot's menu button). The chat is read again afterwards: a bot usually edits the
  /// message or answers with a new one.
  Future<ButtonResult> pressButton(String chatId, String messageId, String button) async {
    final r = await api.pressButton(chatId, messageId, button);
    unawaited(_syncMessages(chatId));
    return r;
  }

  @override
  List<BridgedMessage> messagesOf(String chatId) {
    var real = _messages[chatId] ?? const <BridgedMessage>[];
    // A disappearing message is not shown past its time, even from a copy read earlier.
    final now = DateTime.now().millisecondsSinceEpoch;
    bool gone(BridgedMessage m) => m.expiresAt > 0 && m.expiresAt <= now;
    if (real.any(gone)) {
      real = [
        for (final m in real)
          if (!gone(m)) m,
      ];
    }
    real = _withOverlays(chatId, real);
    final echoes = _echoes[chatId];
    if (echoes == null || echoes.isEmpty) return real;
    final have = {for (final m in real) m.id};
    final shown = [
      for (final e in echoes)
        if (e.confirmedId == null || !have.contains(e.confirmedId)) e.message,
    ];
    if (shown.isEmpty) return real;
    return orderMessages([...real, ...shown]);
  }

  List<String> typingIn(String chatId) => _typing[chatId] ?? const [];

  /// Whether the chat's first page is still on its way.
  bool isOpening(String chatId) => !_opened.contains(chatId) && !_openErrors.containsKey(chatId);

  /// Why the chat's messages could not be read; null when they were.
  String? openError(String chatId) => _openErrors[chatId];

  /// Asks for the chat's messages again after a failure.
  Future<void> retryOpen(String chatId) {
    _openErrors.remove(chatId);
    _opened.remove(chatId);
    _notify();
    return openChat(chatId);
  }

  void _answered(String chatId) {
    _opened.add(chatId);
    _openErrors.remove(chatId);
  }

  bool hasOlder(String chatId) => !(_atStart.contains(chatId)) && (_older[chatId] ?? '').isNotEmpty;

  /// Loads the newest messages of a chat.
  @override
  Future<void> openChat(String chatId) async {
    // What the last visit kept is shown first; the node's page replaces it.
    final reads = api;
    if (reads is CachedMessengerReads && !(_messages[chatId]?.isNotEmpty ?? false)) {
      try {
        final kept = await (reads as CachedMessengerReads).cachedHistory(chatId, limit: 40);
        if (kept != null && kept.messages.isNotEmpty && (_messages[chatId]?.isEmpty ?? true)) {
          onRead?.call({chatId: kept.readMark});
          _messages[chatId] = _merge(const [], kept.messages);
          _older[chatId] = kept.next;
          if (kept.next.isEmpty) _atStart.add(chatId);
          _notify();
        }
      } catch (_) {}
    }
    try {
      final page = await api.history(chatId, limit: 40);
      onRead?.call({chatId: page.readMark});
      _messages[chatId] = _merge(const [], page.messages);
      _older[chatId] = page.next;
      if (page.next.isEmpty) _atStart.add(chatId);
      error = null;
      _answered(chatId);
    } on GatewayException catch (e) {
      error = e.message;
      _openErrors[chatId] = e.message;
    } catch (_) {
      // Anything else (an answer that cannot be read) must not leave the chat loading for good either.
      _openErrors[chatId] = '';
    }
    _notify();
    unawaited(loadChatInfo(chatId));
  }

  Future<void> loadOlder(String chatId) async {
    final token = _older[chatId] ?? '';
    if (token.isEmpty || _atStart.contains(chatId)) return;
    try {
      final page = await api.history(chatId, before: token, limit: 40);
      _messages[chatId] = _merge(_messages[chatId] ?? const [], page.messages);
      _older[chatId] = page.next;
      if (page.next.isEmpty || page.messages.isEmpty) _atStart.add(chatId);
    } on GatewayException catch (e) {
      error = e.message;
    }
    _notify();
  }

  /// The page of [chatId] goes to [m]: at once where it is open, else when it opens.
  void goTo(String chatId, BridgedMessage m) {
    if (m.id.isEmpty) return;
    _goTo[chatId] = m;
    _notify();
  }

  /// The message left for [chatId] by [goTo], once.
  BridgedMessage? takeGoTo(String chatId) => _goTo.remove(chatId);

  /// Reads the chat back until it holds [m]. False when the message is further back than that, or not in the chat any more.
  Future<bool> loadUntil(String id, BridgedMessage m) async {
    var held = _messages[id] ?? const <BridgedMessage>[];
    bool has() => held.any((x) => x.id == m.id);
    var next = _older[id] ?? '';
    final read = <BridgedMessage>[];
    for (var i = 0; !has() && i < _reach && next.isNotEmpty && !_atStart.contains(id); i++) {
      // Past its time: the message was deleted, or never was in this chat.
      if (m.ts > 0 && held.isNotEmpty && held.first.ts < m.ts) break;
      try {
        final page = await api.history(id, before: next, limit: _reachPage);
        read.addAll(page.messages);
        held = _merge(held, page.messages);
        next = page.messages.isEmpty || page.next == next ? '' : page.next;
      } on GatewayException catch (e) {
        error = e.message;
        break;
      }
    }
    if (read.isEmpty) return has();
    // Shown in one go, and only when the message is there: the page would draw every step otherwise.
    if (has()) {
      _messages[id] = _merge(_messages[id] ?? const [], read);
      _older[id] = next;
      if (next.isEmpty) _atStart.add(id);
      _notify();
    }
    return has();
  }

  Future<void> typing(String chatId, {required bool on}) async {
    try {
      await api.typing(chatId, on: on);
    } catch (_) {
      // Typing is a courtesy; it never interrupts anyone.
    }
  }

  Future<void> markRead(String chatId) async {
    if (visitOf(chatId)?.join != null) return; // looking is not reading: nothing is told to the network
    try {
      await _reads.ask(
        chatId,
        _Read(),
        send: (_) => api.markRead(chatId),
        agreed: (read) => _change(chatId, (c) => c.copyWith(unread: read.leaves(c))),
      );
    } on GatewayException {
      // Not being able to mark it read is not worth interrupting anyone for.
    }
  }

  @override
  Future<void> _syncMessages(String chatId) async {
    try {
      final page = await api.history(chatId, limit: 30);
      onRead?.call({chatId: page.readMark});
      _messages[chatId] = _merge(_messages[chatId] ?? const [], page.messages);
      _answered(chatId);
      _settleEchoes(chatId);
      _showNewestInList(chatId);
      _notify();
    } on GatewayException {
      // The next poll tries again.
    }
  }
}
