import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/messenger_api.dart';
import '../../domain/models/messenger.dart';
import '../../core/utils/active_timer.dart';
import '../../domain/models/reaction_choices.dart';

/// What the repository needs of the messenger plugins to sync chats when one is loaded. A plugin
/// host implements it; the repository never imports the host.
abstract interface class ChatSyncPlugins {
  /// Notifies when plugins finish loading (or load again).
  Listenable get changes;

  /// Starts loading the plugins (safe to call repeatedly).
  Future<void> ensureLoaded();

  /// Whether a loaded plugin draws messages of [network].
  bool loadedFor(String network);
}

/// A chat opened from a search without being in the chat list.
class Visit {
  const Visit(this.chat, {this.join});
  final BridgedChat chat;

  /// Joins the chat and answers its id among the person's chats (empty: none yet); null when they are already in it.
  final Future<String> Function()? join;
}

/// The person's messengers: which networks are connected, their chats and the
/// messages of the chats they open. Everything comes from the gateway, in the
/// one shape every network shares.
class MessengerRepository extends ChangeNotifier {
  MessengerRepository(this.api,
      {this.pollEvery = const Duration(seconds: 4),
      this.messagePollEvery = const Duration(milliseconds: 2500),
      this.syncEvery = const Duration(seconds: 3),
      this.syncTries = 60,
      this.typingTimeout = const Duration(seconds: 12)});

  final MessengerApi api;
  final Duration pollEvery;
  final Duration messagePollEvery;

  /// How often a network whose chats are still arriving is asked again, and how many times.
  final Duration syncEvery;
  final int syncTries;

  /// null until the server has been asked; false when it has no gateway (the
  /// messenger features then do not appear at all).
  bool? available;
  /// The networks the node runs (cloud mode).
  List<MessengerPlatform> platforms = const [];

  /// The networks that run on this device (local mode), with their accounts.
  List<MessengerPlatform> devicePlatforms = const [];
  List<BridgedChat> chats = const [];
  String? error;
  bool loadingChats = false;

  /// Where each network's chat list stands (its chats, and whether more are arriving).
  final Map<String, PlatformSync> syncState = {};

  /// Whether a network's chat list is still filling.
  bool isSyncing(String platform) => syncState[platform]?.syncing ?? _syncRunning.contains(platform);

  /// Whether any network's chat list is still filling.
  bool get anySyncing => syncState.values.any((s) => s.syncing) || _syncRunning.isNotEmpty;

  final Map<String, List<BridgedMessage>> _messages = {};
  final Map<String, String> _older = {};
  final Map<String, List<String>> _typing = {};
  final Map<String, Timer> _typingEnds = {};

  /// What a chat with a bot offers (commands, menu app), read once per chat. A null value says the chat is no bot's.
  final Map<String, BotInfo?> _bots = {};
  final Set<String> _botAsked = {};

  /// How long "typing" stands without a fresh sign from the node. The node says it again every few seconds while
  /// the person types and says "stopped" when they stop; this only ends a line whose "stopped" never arrived
  /// (a dropped event, a node that predates it), so a chat never says someone types for good.
  final Duration typingTimeout;
  final Set<String> _atStart = {};
  String? _watching;

  StreamSubscription<GatewayEvent>? _live;
  Timer? _chatPoll;
  Timer? _messagePoll;
  Timer? _retry;
  int _failures = 0;
  bool _liveOn = false;
  bool _disposed = false;

  /// Forgets everything held for the account that was signed in (sign-out, or another account): the chats, their
  /// messages and the networks. Screens still open read the empty state and the next account's first read fills it.
  void reset() {
    chats = const [];
    platforms = const [];
    devicePlatforms = const [];
    error = null;
    available = null;
    syncState.clear();
    _messages.clear();
    _echoes.clear();
    _overlays.clear();
    _older.clear();
    _typing.clear();
    _bots.clear();
    _botAsked.clear();
    _clearTypingTimers();
    _atStart.clear();
    _opened.clear();
    _openErrors.clear();
    _visited.clear();
    _synced.clear();
    _watching = null;
    _chatsFresh = false;
    _platformsAt = null;
    _notify();
  }

  /// Asks whether there is a gateway and, if so, loads the chats, finds the connected networks
  /// (each is read into the chat list) and starts the plugins.
  Future<void> init() async {
    // The chats of the last run show at once (offline cache) while the node is asked.
    unawaited(_showCachedChats());
    available = await api.available();
    notifyListeners();
    if (available != true) return;
    unawaited(_plugins?.ensureLoaded());
    unawaited(refreshPlatforms());
    // The live feed starts with its own snapshot of the chats, so it is asked for now, beside the first read of the list,
    // not after it (it used to wait for the whole list before the first event could arrive).
    if (_liveUsers > 0) startLive();
    await refreshChats();
  }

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

  bool _chatsFresh = false;

  ChatSyncPlugins? _plugins;
  final Set<String> _syncRunning = {};
  final Set<String> _synced = {};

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
        await Future<void>.delayed(syncEvery);
      }
    } finally {
      _syncRunning.remove(platform);
      _notify();
    }
    return last;
  }

  List<MessengerPlatform> get connectedPlatforms => [for (final p in platforms) if (p.logins.isNotEmpty) p];

  /// Whether at least one network has an account (so there is something to read).
  bool get hasAccounts => connectedPlatforms.isNotEmpty || devicePlatforms.any((p) => p.logins.isNotEmpty);

  Future<void> refreshPlatforms() async {
    _platformsAt = DateTime.now();
    try {
      final all = await api.platforms();
      platforms = [for (final p in all) if (!p.onDevice) p];
      devicePlatforms = [for (final p in all) if (p.onDevice) p];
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
      chats = [for (final c in chats) if (c.platform.isEmpty || connectedIds.contains(c.platform)) c];
      _notify();
    }
    for (final id in connected) {
      if (!_synced.contains(id)) unawaited(syncPlatform(id));
    }
  }

  /// Chats the person left or the network removed: a later read that lacks them is believed.
  final Set<String> _gone = {};

  /// A list read while a network is syncing or reconnecting can be short or empty for a moment. A chat that is missing from
  /// it stays on screen while its network has an account and is still syncing, or when the read has no chat of that network at
  /// all (a whole network never vanishes in one read: that is a read in the middle of a sync). A chat that was removed
  /// ([_gone]), or one missing from a network that otherwise answered, goes.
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

  Future<void>? _chatsRead;
  bool _chatsAgain = false;

  /// Reads the chat list. Asked again while a read is under way (a sync's burst of avatar and idle events does this dozens of
  /// times), it does not start another: it makes one more read after the current one, which covers every ask made meanwhile.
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

  DateTime? _platformsAt;

  /// The ids of the networks with an account, as the last [refreshPlatforms] saw them.
  Set<String> get connectedIds => {
        for (final p in connectedPlatforms) p.id,
        for (final p in devicePlatforms) if (p.logins.isNotEmpty) p.id,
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

  BridgedChat? chat(String id) {
    for (final c in chats) {
      if (c.id == id) return c;
    }
    return _visited[id]?.chat;
  }

  /// Chats opened from a search that are not in the list: a public channel being looked at ([Visit.join] set), or one of
  /// the person's own the list has not brought. They never join [chats], and are forgotten when the page closes.
  final Map<String, Visit> _visited = {};

  /// What is known of a chat that is only being looked at; null for any other.
  Visit? visitOf(String chatId) => chats.any((c) => c.id == chatId) ? null : _visited[chatId];

  void visit(Visit v) {
    _visited[v.chat.id] = v;
    _notify();
  }

  /// Ends a visit: what was read of the chat goes with it unless it is one of the person's chats now.
  void endVisit(String chatId) {
    if (_visited.remove(chatId) == null || chats.any((c) => c.id == chatId)) return;
    for (final kept in [_messages, _older, _openErrors, _bots, _goTo]) {
      kept.remove(chatId);
    }
    for (final kept in [_atStart, _opened, _botAsked]) {
      kept.remove(chatId);
    }
  }

  /// A message the person just sent that the network has not confirmed yet: it is drawn at once (the way a direct chat
  /// does) and replaced by the real one. [confirmedId] is the id the node answered with.
  final Map<String, List<_Echo>> _echoes = {};
  int _echoN = 0;

  /// What a chat shows: the node's messages, then the person's sends it has not brought back yet.
  /// The commands and menu app of the bot this chat is with; null for a chat that is no bot's (or not read yet).
  BotInfo? botOf(String chatId) => _bots[chatId];

  /// Reads what only a single read of the chat has (a bot's commands), once per chat and only where the network has bots.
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

  List<BridgedMessage> messagesOf(String chatId) {
    var real = _messages[chatId] ?? const <BridgedMessage>[];
    // A disappearing message is not shown past its time, even from a copy read earlier.
    final now = DateTime.now().millisecondsSinceEpoch;
    bool gone(BridgedMessage m) => m.expiresAt > 0 && m.expiresAt <= now;
    if (real.any(gone)) real = [for (final m in real) if (!gone(m)) m];
    real = _withOverlays(chatId, real);
    final echoes = _echoes[chatId];
    if (echoes == null || echoes.isEmpty) return real;
    final have = {for (final m in real) m.id};
    final shown = [for (final e in echoes) if (e.confirmedId == null || !have.contains(e.confirmedId)) e.message];
    if (shown.isEmpty) return real;
    return orderMessages([...real, ...shown]);
  }

  // ── what the person did, shown before the network answers ───────────────────

  /// Changes to messages the person asked for and the network has not confirmed: a reaction, a delete, a pin, a vote, an edit.
  /// They are drawn over the node's copy at once. One is dropped (the message goes back to how it was) when the network
  /// refuses, and kept a few seconds after it agrees, so a read that was made before the network applied the change does not
  /// flicker the message back.
  final Map<String, List<_Overlay>> _overlays = {};
  static const _overlayHold = Duration(seconds: 10);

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
  Future<T> _optimistic<T>(String chatId, List<(String, BridgedMessage Function(BridgedMessage))> edits, Future<T> Function() call) async {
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
  Future<T> _optimisticChat<T>(String chatId, BridgedChat Function(BridgedChat) apply, BridgedChat Function(BridgedChat) undo, Future<T> Function() call) async {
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

  static BridgedMessage _reacted(BridgedMessage m, String key, bool on) {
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

  static BridgedMessage _voted(BridgedMessage m, List<String> answers) {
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
            PollAnswer(id: a.id, text: a.text, votes: a.votes + (answers.contains(a.id) ? 1 : 0) - (a.mine ? 1 : 0), mine: answers.contains(a.id)),
        ],
      ),
    );
  }

  /// Draws a message the person is sending, at once.
  _Echo _addEcho(String chatId, {String body = '', String replyTo = '', BridgedPoll? poll}) {
    final echo = _Echo(BridgedMessage(
      id: 'pending-${++_echoN}',
      chatId: chatId,
      sender: const BridgedSender(id: '', name: '', me: true),
      kind: 'text',
      body: body,
      ts: DateTime.now().millisecondsSinceEpoch,
      replyTo: replyTo,
      poll: poll,
    ));
    (_echoes[chatId] ??= []).add(echo);
    _notify();
    return echo;
  }

  /// Takes back a message the network refused.
  void _dropEcho(String chatId, _Echo? echo) {
    if (echo == null) return;
    _echoes[chatId]?.remove(echo);
    _notify();
  }

  /// Whether [id] is a send the network has not confirmed yet.
  bool isUnconfirmed(String id) => _echoes.values.any((l) => l.any((e) => e.message.id == id));

  /// Drops the echoes the node's own messages have replaced.
  void _settleEchoes(String chatId) {
    final echoes = _echoes[chatId];
    if (echoes == null) return;
    final have = {for (final m in _messages[chatId] ?? const <BridgedMessage>[]) m.id};
    echoes.removeWhere((e) => e.confirmedId != null && have.contains(e.confirmedId));
    if (echoes.isEmpty) _echoes.remove(chatId);
  }
  List<String> typingIn(String chatId) => _typing[chatId] ?? const [];

  /// The chats whose newest page has been answered at least once (with messages, or with none), and why the last ask failed.
  /// A chat with nothing to show is loading only until then: an empty answer is an answer, and a failed one can be retried.
  final Set<String> _opened = {};
  final Map<String, String> _openErrors = {};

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

  /// Loads the newest messages of a chat and marks it read.
  Future<void> openChat(String chatId) async {
    // What the last visit kept is shown first; the node's page replaces it.
    final reads = api;
    if (reads is CachedMessengerReads && !(_messages[chatId]?.isNotEmpty ?? false)) {
      try {
        final kept = await (reads as CachedMessengerReads).cachedHistory(chatId, limit: 40);
        if (kept != null && kept.messages.isNotEmpty && (_messages[chatId]?.isEmpty ?? true)) {
          _messages[chatId] = _merge(const [], kept.messages);
          _older[chatId] = kept.next;
          if (kept.next.isEmpty) _atStart.add(chatId);
          _notify();
        }
      } catch (_) {}
    }
    try {
      final page = await api.history(chatId, limit: 40);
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
    unawaited(markRead(chatId));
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

  /// The message a chat should show when it opens, left by whoever opens it (a search answer).
  final Map<String, BridgedMessage> _goTo = {};

  void goTo(String chatId, BridgedMessage m) {
    if (m.id.isNotEmpty) _goTo[chatId] = m;
  }

  /// The message left for [chatId] by [goTo], once.
  BridgedMessage? takeGoTo(String chatId) => _goTo.remove(chatId);

  /// How many messages are read back at most to reach one of them: the chat draws all it holds.
  static const _reach = 10, _reachPage = 100;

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
    final before = chat(chatId)?.unread ?? 0;
    try {
      // The badge goes at once; it comes back if the network could not be told.
      await _optimisticChat(chatId, (c) => c.copyWith(unread: 0), (c) => c.copyWith(unread: before), () => api.markRead(chatId));
    } on GatewayException {
      // Not being able to mark it read is not worth interrupting anyone for.
    }
  }

  /// Sends a message to the network. Returns the new message's id.
  Future<String> send(String chatId, String text, {String replyTo = '', String editOf = '', bool silent = false, int scheduleAt = 0}) async {
    // The message is on screen before the network answers (a send used to wait for the next answer of the live feed, which
    // could be seconds late). An edit changes a message already there, so it has no echo.
    _Echo? echo;
    // A scheduled message is not in the chat yet, so nothing is shown for it.
    if (editOf.isEmpty && text.trim().isNotEmpty && scheduleAt == 0) {
      echo = _addEcho(chatId, body: text, replyTo: replyTo);
    }
    final String id;
    try {
      Future<String> call() => api.send(chatId, text, replyTo: replyTo, editOf: editOf, silent: silent, scheduleAt: scheduleAt, txn: echo == null ? '' : 'app-${echo.message.id}-${DateTime.now().microsecondsSinceEpoch}');
      // An edit shows the new text at once; the old one comes back if the network refuses it.
      id = editOf.isEmpty ? await call() : await _optimistic(chatId, [(editOf, (m) => m.copyWith(body: text, html: '', edited: true))], call);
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

  final Map<String, (DateTime, ReactionChoices)> _reactionChoices = {};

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

  Future<void> react(String chatId, String eventId, String key, {required bool on}) => setReaction(chatId, eventId, on ? key : '', remove: on ? const [] : [key]);

  /// Puts [key] on a message (when it is not empty) after taking [remove] off it (a network that takes one reaction per
  /// message replaces it). The message shows the end result at once; the calls go in order, and if one is refused the message
  /// goes back to how it was.
  Future<void> setReaction(String chatId, String eventId, String key, {List<String> remove = const []}) async {
    await _optimistic(chatId, [
      (eventId, (m) {
        var out = m;
        for (final k in remove) {
          out = _reacted(out, k, false);
        }
        return key.isEmpty ? out : _reacted(out, key, true);
      }),
    ], () async {
      for (final k in remove) {
        await api.react(chatId, eventId, k, on: false);
      }
      if (key.isNotEmpty) await api.react(chatId, eventId, key, on: true);
    });
    unawaited(_syncMessages(chatId));
  }

  /// Sends a file, a photo or a voice note. The message is read back at once, so it is on the
  /// screen without waiting for the stream.
  Future<String> sendMedia(String chatId, Uint8List bytes,
      {required String name, required String mime, String caption = '', String replyTo = '', bool voice = false, int width = 0, int height = 0, int durationMs = 0, bool silent = false, int scheduleAt = 0, bool viewOnce = false, bool videoNote = false}) async {
    // The bubble is on the screen while the file goes up (it can take a while): the caption, or the file's name, until the real
    // message comes back. A scheduled message is not in the chat yet.
    final echo = scheduleAt == 0 ? _addEcho(chatId, body: caption.isNotEmpty ? caption : name, replyTo: replyTo) : null;
    final String id;
    try {
      id = await api.sendMedia(chatId, bytes,
          name: name, mime: mime, caption: caption, replyTo: replyTo, voice: voice, width: width, height: height, durationMs: durationMs, silent: silent, scheduleAt: scheduleAt, viewOnce: viewOnce, videoNote: videoNote);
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

  /// Starts a thread under a message and makes the new chat known, so that it can be opened.
  Future<String> startThread(String chatId, String messageId, String name) async {
    final id = await api.startThread(chatId, messageId, name);
    if (id.isNotEmpty) await openChat(id);
    return id;
  }

  Future<void> pinMessage(String chatId, String messageId, {required bool on}) async {
    await _optimistic(chatId, [(messageId, (m) => m.copyWith(pinned: on))], () => api.pinMessage(chatId, messageId, on: on));
    unawaited(_syncMessages(chatId));
  }

  Future<void> star(String chatId, String messageId, {required bool on}) async {
    await _optimistic(chatId, [(messageId, (m) => m.copyWith(starred: on))], () => api.star(chatId, messageId, on: on));
    unawaited(_syncMessages(chatId));
  }

  Future<void> setDisappear(String chatId, int seconds) async {
    final before = chat(chatId)?.disappearAfter ?? 0;
    await _optimisticChat(chatId, (c) => c.copyWith(disappearAfter: seconds), (c) => c.copyWith(disappearAfter: before), () => api.setDisappear(chatId, seconds));
    unawaited(refreshChats());
  }

  /// Sends a location or a contact card.
  Future<String> sendRich(String chatId, String kind, {double lat = 0, double lng = 0, String name = '', String address = '', String phone = '', String replyTo = '', bool silent = false}) async {
    final echo = _addEcho(chatId, body: name.isNotEmpty ? name : (kind == 'contact' ? phone : '$lat, $lng'), replyTo: replyTo);
    final String id;
    try {
      id = await api.sendRich(chatId, kind, lat: lat, lng: lng, name: name, address: address, phone: phone, replyTo: replyTo, silent: silent);
    } catch (_) {
      _dropEcho(chatId, echo);
      rethrow;
    }
    echo.confirmedId = id;
    _settleEchoes(chatId);
    unawaited(_syncMessages(chatId));
    return id;
  }

  Future<String> startPoll(String chatId, {required String question, required List<String> answers, int maxSelections = 1, bool hidden = false}) async {
    final echo = _addEcho(chatId,
        poll: BridgedPoll(
          question: question,
          answers: [for (var i = 0; i < answers.length; i++) PollAnswer(id: 'pending-$i', text: answers[i])],
          maxSelections: maxSelections,
          disclosed: !hidden,
        ));
    final String id;
    try {
      id = await api.startPoll(chatId, question: question, answers: answers, maxSelections: maxSelections, hidden: hidden);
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

  /// Leaves a group. The chat is gone from the list as soon as the network let the person go.
  Future<GroupOutcome> leaveGroup(String chatId) async {
    final out = await api.leaveGroup(chatId);
    if (out.ok) {
      chats = [for (final c in chats) if (c.id != chatId) c];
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
      chats = [for (final c in chats) if (c.id != chatId) c];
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

  // ── live ────────────────────────────────────────────────────────────────────

  bool? _liveSubscribed;

  /// Starts following changes: the gateway's event stream where the platform
  /// can read one, otherwise a gentle poll.
  int _liveUsers = 0;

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

  void startLive() {
    if (_liveOn || available != true) return;
    _liveOn = true;
    _connect();
  }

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

  Future<void> _syncMessages(String chatId) async {
    try {
      final page = await api.history(chatId, limit: 30);
      _messages[chatId] = _merge(_messages[chatId] ?? const [], page.messages);
      _answered(chatId);
      _settleEchoes(chatId);
      _notify();
    } on GatewayException {
      // The next poll tries again.
    }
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

  /// Brings the chat list up to date with a message that just arrived (or changed). A chat the list does not have yet is read.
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
    chats = _sorted([for (final x in chats) x.id == c.id ? x.copyWith(last: m, activityAt: m.ts > c.activityAt ? m.ts : c.activityAt, unread: unread) : x]);
  }

  static List<BridgedChat> _sorted(List<BridgedChat> list) =>
      [...list]..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.activityAt != a.activityAt ? b.activityAt.compareTo(a.activityAt) : a.title.compareTo(b.title));

  /// Folds [incoming] into [current]: a message with a known id replaces the
  /// old one (an edit, a reaction), a new one is placed by time.
  static List<BridgedMessage> _merge(List<BridgedMessage> current, List<BridgedMessage> incoming) {
    final byId = {for (final m in current) m.id: m};
    for (final m in incoming) {
      byId[m.id] = m;
    }
    return orderMessages(byId.values);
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

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clearTypingTimers();
    _plugins?.changes.removeListener(_pluginsChanged);
    stopLive();
    super.dispose();
  }
}

class _Overlay {
  _Overlay(this.id, this.edit);
  final String id;
  final BridgedMessage Function(BridgedMessage) edit;

  /// Null while the network has not answered; then the time after which the node's own copy is trusted again.
  DateTime? until;
}

class _Echo {
  _Echo(this.message);
  final BridgedMessage message;
  String? confirmedId;
}
