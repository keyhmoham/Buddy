part of '../messenger_repository.dart';

/// [m] over the copy that is [held] of it. A deletion says neither who wrote the message nor when, so those stay; and it is
/// final, whatever an older copy says.
BridgedMessage _over(BridgedMessage? held, BridgedMessage m) =>
    held != null && (held.redacted || m.redacted) ? held.copyWith(redacted: true) : m;

/// The newest message that is left of [held] without [id]; null when none is, or when [held] does not reach that far.
BridgedMessage? _leftWithout(List<BridgedMessage> held, String id) =>
    held.any((m) => m.id == id) ? held.where((m) => !m.redacted && m.id != id).lastOrNull : null;

/// Messages that are deleted, here or anywhere else. The list then says what is left of the chat: its newest message, the
/// time of that one, and what is unread among it.
mixin _MessengerDeleting on _MessengerBase {
  Future<void> deleteMessage(String chatId, String id) async {
    await _optimistic(chatId, [(id, (m) => m.copyWith(redacted: true))], () => api.deleteMessage(chatId, id));
    _deleted(chatId, id);
    _notify();
    unawaited(_syncMessages(chatId));
  }

  /// Takes that a message is deleted, which can be said more than once.
  @override
  void _deleted(String chatId, String id) {
    final held = _messages[chatId] ?? const [];
    final known = _known.where((c) => c.id == chatId).firstOrNull;
    final isLast = known?.last?.id == id;
    final gone = held.where((m) => m.id == id).firstOrNull ?? (isLast ? known!.last : null);
    if (gone?.redacted ?? false) return;
    if (gone != null && _messages.containsKey(chatId)) {
      _messages[chatId] = [for (final m in held) m.id == id ? m.copyWith(redacted: true) : m];
    }
    if (known == null) return;
    final unread = _unreadWithout(known, held, gone);
    // Then it was not the last one either: only the count can differ, and the node has it.
    if (unread == null) return unawaited(refreshChats());
    final left = isLast ? _leftWithout(held, id) : null;
    _change(
      chatId,
      (c) => c.copyWith(
        unread: unread,
        last: isLast ? left ?? gone!.copyWith(redacted: true) : null,
        activityAt: left?.ts,
      ),
    );
    if (isLast && left == null) unawaited(_readWhatIsLeft(chatId, id));
    _showChats();
  }

  /// How much of a chat is unread without [gone]; null when what is [held] of it does not tell.
  static int? _unreadWithout(BridgedChat known, List<BridgedMessage> held, BridgedMessage? gone) {
    final unread = known.unread, last = known.last?.id;
    if (unread == 0 || (gone?.sender.me ?? false)) return unread;
    if (gone == null) return null;
    if (gone.id == last) return unread - 1;
    if (!held.any((m) => m.id == last)) return null;
    final unseen = held.reversed.where((m) => !m.sender.me && !m.redacted).take(unread);
    return unseen.any((m) => m.id == gone.id) ? unread - 1 : unread;
  }

  /// Asks for the newest message of a chat whose last one, [deleted], is gone and of which nothing else is held.
  Future<void> _readWhatIsLeft(String chatId, String deleted) async {
    try {
      final page = await api.history(chatId, limit: 30);
      // Someone wrote meanwhile, or the chat is gone.
      if (_disposed || _known.where((c) => c.id == chatId).firstOrNull?.last?.id != deleted) return;
      final left = orderMessages(page.messages.where((m) => !m.redacted && m.id != deleted)).lastOrNull;
      _change(chatId, (c) => c.copyWith(last: left, clearLast: left == null, activityAt: left?.ts));
      _chatsChanged();
    } on GatewayException {
      // The row says that the message was deleted until the list is read again.
    }
  }

  /// The last message of a chat as its row shows it: with what the person is changing of it, and the one before it once it
  /// is deleted.
  @override
  BridgedMessage? _lastShown(BridgedChat c) {
    final last = c.last;
    if (last == null) return null;
    final held = _messages[c.id];
    final gone = held?.any((m) => m.id == last.id && m.redacted) ?? false;
    final now = gone ? last.copyWith(redacted: true) : _withOverlays(c.id, [last]).single;
    return now.redacted ? _leftWithout(_withOverlays(c.id, held ?? const []), last.id) ?? now : now;
  }
}
