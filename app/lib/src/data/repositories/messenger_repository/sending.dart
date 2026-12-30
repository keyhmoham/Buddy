part of '../messenger_repository.dart';

const _overlayHold = Duration(seconds: 10);

BridgedMessage _reacted(BridgedMessage m, String key, bool on) {
  final list = [...m.reactions];
  final i = list.indexWhere((r) => r.key == key);
  if (on) {
    if (i < 0) {
      list.add(BridgedReaction(key: key, count: 1, mine: true));
    } else if (!list[i].mine) {
      list[i] = BridgedReaction(key: key, count: list[i].count + 1, mine: true, by: list[i].by);
    }
  } else if (i >= 0 && list[i].mine) {
    final n = list[i].count - 1;
    if (n <= 0) {
      list.removeAt(i);
    } else {
      list[i] = BridgedReaction(key: key, count: n, mine: false, by: list[i].by);
    }
  }
  return m.copyWith(reactions: list);
}

BridgedMessage _voted(BridgedMessage m, List<String> answers) {
  final p = m.poll;
  if (p == null) return m;
  final was = p.answers.any((a) => a.mine);
  final now = answers.isNotEmpty;
  return m.copyWith(
    poll: BridgedPoll(
      question: p.question,
      maxSelections: p.maxSelections,
      disclosed: p.disclosed,
      ended: p.ended,
      voters: p.voters + (now && !was ? 1 : 0) - (!now && was ? 1 : 0),
      answers: [
        for (final a in p.answers)
          PollAnswer(
            id: a.id,
            text: a.text,
            votes: a.votes + (answers.contains(a.id) ? 1 : 0) - (a.mine ? 1 : 0),
            mine: answers.contains(a.id),
          ),
      ],
    ),
  );
}

/// What the person does in a chat, shown at once and settled when the network answers.
mixin _MessengerSending on _MessengerBase {
  @override
  List<BridgedMessage> _withOverlays(String chatId, List<BridgedMessage> real) {
    final list = _overlays[chatId];
    if (list == null || list.isEmpty) return real;
    final now = DateTime.now();
    var out = real;
    for (final o in list) {
      if (o.until != null && o.until!.isBefore(now)) continue;
      var changed = false;
      final next = <BridgedMessage>[];
      for (final m in out) {
        if (m.id == o.id) {
          next.add(o.edit(m));
          changed = true;
        } else {
          next.add(m);
        }
      }
      if (changed) out = next;
    }
    return out;
  }

  /// Shows [edits] (message id and what changes) at once, then runs [call]. Whatever [call] throws, the changes are taken back.
  Future<T> _optimistic<T>(
    String chatId,
    List<(String, BridgedMessage Function(BridgedMessage))> edits,
    Future<T> Function() call,
  ) async {
    final os = [for (final e in edits) _Overlay(e.$1, e.$2)];
    final now = DateTime.now();
    (_overlays[chatId] ??= []).removeWhere((o) => o.until != null && o.until!.isBefore(now));
    _overlays[chatId]!.addAll(os);
    _notify();
    final T r;
    try {
      r = await call();
    } catch (_) {
      _overlays[chatId]?.removeWhere(os.contains);
      _notify();
      rethrow;
    }
    final until = DateTime.now().add(_overlayHold);
    for (final o in os) {
      o.until = until;
    }
    return r;
  }

  /// Changes a chat of the list at once; [undo] puts it back when [call] fails.
  @override
  Future<T> _optimisticChat<T>(
    String chatId,
    BridgedChat Function(BridgedChat) apply,
    BridgedChat Function(BridgedChat) undo,
    Future<T> Function() call,
  ) async {
    final c = chat(chatId);
    if (c != null) {
      chats = _sorted([for (final x in chats) x.id == chatId ? apply(x) : x]);
      _notify();
    }
    try {
      return await call();
    } catch (_) {
      if (c != null && chat(chatId) != null) {
        chats = _sorted([for (final x in chats) x.id == chatId ? undo(x) : x]);
        _notify();
      }
      rethrow;
    }
  }

  /// Draws a message the person is sending, at once.
  _Echo _addEcho(String chatId, {String body = '', String replyTo = '', BridgedPoll? poll}) {
    final echo = _Echo(
      BridgedMessage(
        id: 'pending-${++_echoN}',
        chatId: chatId,
        sender: const BridgedSender(id: '', name: '', me: true),
        kind: 'text',
        body: body,
        ts: DateTime.now().millisecondsSinceEpoch,
        replyTo: replyTo,
        poll: poll,
      ),
    );
    (_echoes[chatId] ??= []).add(echo);
    _showNewestInList(chatId);
    _notify();
    return echo;
  }

  /// Takes back a message the network refused.
  void _dropEcho(String chatId, _Echo? echo) {
    if (echo == null) return;
    _echoes[chatId]?.remove(echo);
    final c = chat(chatId);
    if (c?.last?.id == echo.message.id) unawaited(refreshChats()); // the list shows it no longer
    _notify();
  }

  /// Whether [id] is a send the network has not confirmed yet.
  bool isUnconfirmed(String id) => _echoes.values.any((l) => l.any((e) => e.message.id == id));

  /// Drops the echoes the node's own messages have replaced.
  @override
  void _settleEchoes(String chatId) {
    final echoes = _echoes[chatId];
    if (echoes == null) return;
    final have = {for (final m in _messages[chatId] ?? const <BridgedMessage>[]) m.id};
    echoes.removeWhere((e) => e.confirmedId != null && have.contains(e.confirmedId));
    if (echoes.isEmpty) _echoes.remove(chatId);
  }

  /// Sends a message to the network. Returns the new message's id.
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    bool silent = false,
    int scheduleAt = 0,
  }) async {
    // The message is on screen before the network answers (a send used to wait for the next answer of the live feed, which
    // could be seconds late). An edit changes a message already there, so it has no echo.
    _Echo? echo;
    // A scheduled message is not in the chat yet, so nothing is shown for it.
    if (editOf.isEmpty && text.trim().isNotEmpty && scheduleAt == 0) {
      echo = _addEcho(chatId, body: text, replyTo: replyTo);
    }
    final String id;
    try {
      Future<String> call() => api.send(
        chatId,
        text,
        replyTo: replyTo,
        editOf: editOf,
        silent: silent,
        scheduleAt: scheduleAt,
        txn: echo == null ? '' : 'app-${echo.message.id}-${DateTime.now().microsecondsSinceEpoch}',
      );
      // An edit shows the new text at once; the old one comes back if the network refuses it.
      id = editOf.isEmpty
          ? await call()
          : await _optimistic(chatId, [(editOf, (m) => m.copyWith(body: text, html: '', edited: true))], call);
    } catch (_) {
      _dropEcho(chatId, echo);
      rethrow;
    }
    if (echo != null) {
      echo.confirmedId = id;
      _settleEchoes(chatId);
    }
    // Read the chat back at once whether or not a live feed runs: the feed's answer is the slower way to the screen.
    unawaited(_syncMessages(chatId));
    return id;
  }

  Future<void> deleteMessage(String chatId, String eventId) async {
    await _optimistic(chatId, [(eventId, (m) => m.copyWith(redacted: true))], () => api.deleteMessage(chatId, eventId));
    unawaited(_syncMessages(chatId));
  }

  /// Which emoji [chatId] takes. Asked of the node and kept a few minutes (an admin can change it); where it cannot
  /// say (an older node, a device chat, no network) the chat's [caps] do.
  Future<ReactionChoices> reactionChoices(String chatId, BridgedCaps caps) async {
    final kept = _reactionChoices[chatId];
    if (kept != null && DateTime.now().difference(kept.$1) < const Duration(minutes: 5)) return kept.$2;
    try {
      final choices = await api.reactionChoices(chatId);
      _reactionChoices[chatId] = (DateTime.now(), choices);
      return choices;
    } catch (_) {
      return ReactionChoices.fromCaps(caps);
    }
  }

  Future<void> react(String chatId, String eventId, String key, {required bool on}) =>
      setReaction(chatId, eventId, on ? key : '', remove: on ? const [] : [key]);

  /// Puts [key] on a message (when it is not empty) after taking [remove] off it (a network that takes one reaction per
  /// message replaces it). The message shows the end result at once; the calls go in order, and if one is refused the message
  /// goes back to how it was.
  Future<void> setReaction(String chatId, String eventId, String key, {List<String> remove = const []}) async {
    await _optimistic(
      chatId,
      [
        (
          eventId,
          (m) {
            var out = m;
            for (final k in remove) {
              out = _reacted(out, k, false);
            }
            return key.isEmpty ? out : _reacted(out, key, true);
          },
        ),
      ],
      () async {
        for (final k in remove) {
          await api.react(chatId, eventId, k, on: false);
        }
        if (key.isNotEmpty) await api.react(chatId, eventId, key, on: true);
      },
    );
    unawaited(_syncMessages(chatId));
  }

  /// Sends a file, a photo or a voice note. The message is read back at once, so it is on the
  /// screen without waiting for the stream.
  Future<String> sendMedia(
    String chatId,
    Uint8List bytes, {
    required String name,
    required String mime,
    String caption = '',
    String replyTo = '',
    bool voice = false,
    int width = 0,
    int height = 0,
    int durationMs = 0,
    bool silent = false,
    int scheduleAt = 0,
    bool viewOnce = false,
    bool videoNote = false,
  }) async {
    // The bubble is on the screen while the file goes up (it can take a while): the caption, or the file's name, until the real
    // message comes back. A scheduled message is not in the chat yet.
    final echo = scheduleAt == 0 ? _addEcho(chatId, body: caption.isNotEmpty ? caption : name, replyTo: replyTo) : null;
    final String id;
    try {
      id = await api.sendMedia(
        chatId,
        bytes,
        name: name,
        mime: mime,
        caption: caption,
        replyTo: replyTo,
        voice: voice,
        width: width,
        height: height,
        durationMs: durationMs,
        silent: silent,
        scheduleAt: scheduleAt,
        viewOnce: viewOnce,
        videoNote: videoNote,
      );
    } catch (_) {
      _dropEcho(chatId, echo);
      rethrow;
    }
    if (echo != null) {
      echo.confirmedId = id;
      _settleEchoes(chatId);
    }
    unawaited(_syncMessages(chatId));
    return id;
  }

  /// Forwards messages to another chat of the same account.
  Future<void> forward(String chatId, List<String> messageIds, String toChatId) async {
    await api.forward(chatId, messageIds, toChatId);
    unawaited(_syncMessages(toChatId));
  }

  /// Forwards messages to several chats of any network or login. Each result says whether that chat got them.
  Future<List<ForwardResult>> forwardMany(
    String chatId,
    List<String> messageIds,
    List<String> targets, {
    bool hideAuthor = false,
    String comment = '',
  }) async {
    final out = await api.forwardMany(chatId, messageIds, targets, hideAuthor: hideAuthor, comment: comment);
    for (final r in out) {
      if (r.ok) unawaited(_syncMessages(r.to));
    }
    return out;
  }

  /// Keeps a chat's file as a Decillion file of the person's own; its id goes into a Decillion message.
  Future<String> keepMedia(String mediaUrl, {String chat = ''}) => api.keepMedia(mediaUrl, chat: chat);

  /// Starts a thread under a message and makes the new chat known, so that it can be opened.
  Future<String> startThread(String chatId, String messageId, String name) async {
    final id = await api.startThread(chatId, messageId, name);
    if (id.isNotEmpty) await openChat(id);
    return id;
  }

  Future<void> pinMessage(String chatId, String messageId, {required bool on}) async {
    await _optimistic(chatId, [
      (messageId, (m) => m.copyWith(pinned: on)),
    ], () => api.pinMessage(chatId, messageId, on: on));
    unawaited(_syncMessages(chatId));
  }

  Future<void> star(String chatId, String messageId, {required bool on}) async {
    await _optimistic(chatId, [(messageId, (m) => m.copyWith(starred: on))], () => api.star(chatId, messageId, on: on));
    unawaited(_syncMessages(chatId));
  }

  /// Sends a location or a contact card.
  Future<String> sendRich(
    String chatId,
    String kind, {
    double lat = 0,
    double lng = 0,
    String name = '',
    String address = '',
    String phone = '',
    String replyTo = '',
    bool silent = false,
  }) async {
    final echo = _addEcho(
      chatId,
      body: name.isNotEmpty ? name : (kind == 'contact' ? phone : '$lat, $lng'),
      replyTo: replyTo,
    );
    final String id;
    try {
      id = await api.sendRich(
        chatId,
        kind,
        lat: lat,
        lng: lng,
        name: name,
        address: address,
        phone: phone,
        replyTo: replyTo,
        silent: silent,
      );
    } catch (_) {
      _dropEcho(chatId, echo);
      rethrow;
    }
    echo.confirmedId = id;
    _settleEchoes(chatId);
    unawaited(_syncMessages(chatId));
    return id;
  }

  Future<String> startPoll(
    String chatId, {
    required String question,
    required List<String> answers,
    int maxSelections = 1,
    bool hidden = false,
  }) async {
    final echo = _addEcho(
      chatId,
      poll: BridgedPoll(
        question: question,
        answers: [for (var i = 0; i < answers.length; i++) PollAnswer(id: 'pending-$i', text: answers[i])],
        maxSelections: maxSelections,
        disclosed: !hidden,
      ),
    );
    final String id;
    try {
      id = await api.startPoll(
        chatId,
        question: question,
        answers: answers,
        maxSelections: maxSelections,
        hidden: hidden,
      );
    } catch (_) {
      _dropEcho(chatId, echo);
      rethrow;
    }
    echo.confirmedId = id;
    _settleEchoes(chatId);
    unawaited(_syncMessages(chatId));
    return id;
  }

  Future<void> vote(String chatId, String pollId, List<String> answers) async {
    await _optimistic(chatId, [(pollId, (m) => _voted(m, answers))], () => api.vote(chatId, pollId, answers));
    unawaited(_syncMessages(chatId));
  }
}
