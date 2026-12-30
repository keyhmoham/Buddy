import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../core/cache/read_cache.dart';
import '../../domain/models/gateway_exception.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_find.dart';
import '../../domain/models/messenger_group.dart';
import '../../domain/models/messenger_login.dart';
import '../../domain/models/messenger_message.dart';
import '../../domain/models/reaction_choices.dart';
import '../../domain/models/receipt.dart';
import '../services/messenger_api.dart';
import '../services/node_messenger_api.dart';
import 'engine.dart';
import 'local_messenger_hub.dart';
import 'room_sync.dart';

/// What the app talks to: the node's messenger features, plus the networks that run on this device.
/// A chat id that starts `lc_` (and a login process or id that starts `acct_`) belongs to the engine;
/// everything else goes to the node exactly as before. Where a feature only exists on the node (groups,
/// polls, agent access, plugins that draw messages), a chat on this device says so instead of failing oddly.
class CompositeMessengerApi implements MessengerApi, CachedMessengerReads, MessengerFinder, ChatSearcher {
  CompositeMessengerApi(this.node, this.hub);
  final NodeMessengerApi node;
  final LocalMessengerHub hub;

  LocalMessengerEngine? get _e => hub.engine;
  LocalMessengerEngine get _local {
    final e = _e;
    if (e == null) throw const GatewayException('unavailable', 'Messengers on this device are not running.');
    return e;
  }

  static bool _isLocalProcess(String id) => id.startsWith('acct_');

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on GatewayException {
      rethrow;
    } on StateError catch (e) {
      throw GatewayException('local', e.message, source: 'device');
    }
  }

  GatewayException get _nodeOnly => const GatewayException(
    'unsupported',
    'That is not available for chats that run on this device.',
    source: 'device',
  );

  void reset() => node.reset();

  // ── status and networks ──
  @override
  Future<bool> available() async => await node.available() || _e != null;

  @override
  Future<List<MessengerPlatform>> platforms() async {
    List<MessengerPlatform> cloud = const [];
    try {
      cloud = await node.platforms();
    } on GatewayException {
      if (_e == null) rethrow;
    }
    return [...cloud, ...?_e?.platforms()];
  }

  // ── login ──
  /// The step each on-device login is on (the node's browser signs in for a plugin's own step).
  final _rawSteps = <String, Map<String, dynamic>>{};

  /// A sign-in browser of the node for a local login: its session → the handoff process to take the values from.
  final _handoffs = <String, String>{};

  @override
  Future<LoginStep> startLogin(String platform, String flow, {bool local = false}) {
    if (!local) return node.startLogin(platform, flow);
    return _guard(() async {
      final s = await _local.loginStart(platform, flow);
      _rawSteps[s.step.processId] = s.raw;
      return s.step;
    });
  }

  @override
  Future<LoginStep> loginStep(
    String process,
    String stepId,
    String type,
    Map<String, dynamic> data, {
    String paste = '',
    String browser = '',
  }) {
    if (!_isLocalProcess(process)) return node.loginStep(process, stepId, type, data, paste: paste, browser: browser);
    return _guard(() async {
      var values = data;
      if (browser.isNotEmpty) {
        // The node's browser signed in for this device: take what it found, once (the node forgets it), and answer the plugin here.
        final p = _handoffs.remove(browser);
        if (p == null) throw const GatewayException('bad_input', 'This sign-in has ended. Start again.', status: 400);
        try {
          values = await node.browserHandoff(p, browser);
        } catch (_) {
          unawaited(node.browserHandoffCancel(p).catchError((Object _) {}));
          rethrow;
        }
        if (values.isEmpty) {
          unawaited(node.browserHandoffCancel(p).catchError((Object _) {}));
          throw const GatewayException('bad_input', 'The sign-in did not give any values. Sign in again.', status: 400);
        }
      } else if (paste.isNotEmpty) {
        // The node's paste reader (cURL, a Cookie header) is a node feature and local mode never reaches the node: the one form read here is a JSON object.
        values = _readPaste(paste);
      }
      final deadline = DateTime.now().add(const Duration(minutes: 30));
      while (true) {
        final a = await _local.loginStep(process, stepId, type, values);
        switch (a) {
          case LocalStep(:final step, :final raw):
            _rawSteps[process] = raw;
            return step;
          case LocalBadInput(:final message):
            throw GatewayException('bad_input', message, status: 400);
          case LocalPending():
            if (DateTime.now().isAfter(deadline)) {
              throw const GatewayException('timeout', 'This took too long. Start again.', status: 504);
            }
            await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
    });
  }

  static Map<String, dynamic> _readPaste(String paste) {
    try {
      final j = jsonDecode(paste);
      if (j is Map) {
        final out = <String, dynamic>{
          for (final e in j.entries)
            if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value,
        };
        if (out.isNotEmpty) return out;
      }
    } catch (_) {
      // not JSON
    }
    throw const GatewayException(
      'bad_input',
      'On this device a paste must be a JSON object of the cookie values, like {"sid": "…"}. Or sign in with the button above.',
      status: 400,
    );
  }

  @override
  Future<BrowserSession> browserStart(String process, {required int width, required int height}) {
    if (!_isLocalProcess(process)) return node.browserStart(process, width: width, height: height);
    return _guard(() async {
      final step = _rawSteps[process];
      if (step == null) throw const GatewayException('bad_input', 'This sign-in has ended. Start again.');
      final s = await node.browserHandoffStart(step, width: width, height: height);
      _handoffs[s.session] = s.process;
      return s;
    });
  }

  @override
  Future<void> cancelLogin(String process) async {
    if (!_isLocalProcess(process)) return node.cancelLogin(process);
    _rawSteps.remove(process);
    await _e?.loginCancel(process);
  }

  @override
  Future<void> logout(String platform, String loginId) async {
    if (!loginId.startsWith('acct_')) return node.logout(platform, loginId);
    await _guard(() => _local.logout(platform, loginId));
  }

  @override
  Future<void> setAgentsOutside(String platform, String loginId, {required bool on}) =>
      node.setAgentsOutside(platform, loginId, on: on);

  @override
  Future<PlatformSync> syncPlatform(String platform) => node.syncPlatform(platform);

  // ── chats ──
  @override
  Future<List<BridgedChat>?> cachedChats() async {
    final chats = await node.cachedChats();
    return chats?.where((c) => !isLocalChat(c.id)).toList();
  }

  @override
  Future<HistoryPage?> cachedHistory(String chatId, {int limit = 40}) async {
    if (isLocalChat(chatId)) return null;
    return node.cachedHistory(chatId, limit: limit);
  }

  @override
  Future<List<BridgedChat>> chats() async {
    List<BridgedChat> cloud = const [];
    try {
      cloud = (await node.chats()).where((c) => !isLocalChat(c.id)).toList();
    } on GatewayException {
      if (_e == null) rethrow;
    }
    return [...cloud, ...?_e?.chats()];
  }

  @override
  Future<HistoryPage> history(String chatId, {String before = '', int limit = 40}) => isLocalChat(chatId)
      ? _guard(() => _local.history(chatId, before: before, limit: limit))
      : node.history(chatId, before: before, limit: limit);

  /// A chat on this device is read back here, a few pages for each ask, as the node does for a network without a search.
  @override
  Future<ChatMatches> searchChat(String chatId, String query, {String cursor = ''}) async {
    if (!isLocalChat(chatId)) return node.searchChat(chatId, query, cursor: cursor);
    final found = <BridgedMessage>[];
    var before = cursor, until = 0;
    for (var i = 0; i < 5 && found.length < 30; i++) {
      final page = await _guard(() => _local.history(chatId, before: before, limit: 100));
      for (final m in page.messages) {
        if (until == 0 || m.ts < until) until = m.ts;
        if (!m.redacted && !m.viewOnce && ReadCache.holdsWords('${m.body} ${m.media?.name ?? ''}', query)) found.add(m);
      }
      before = page.next == before || page.messages.isEmpty ? '' : page.next;
      if (before.isEmpty) break;
    }
    found.sort((a, b) => b.ts.compareTo(a.ts));
    return ChatMatches(messages: found, next: before, until: until);
  }

  @override
  Future<MemberPage> searchMembers(String chatId, String query, {String cursor = ''}) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.searchMembers(chatId, query, cursor: cursor);

  @override
  Future<LibraryPage> library(String chatId, {String kind = 'all', String before = '', int limit = 60}) =>
      isLocalChat(chatId)
      ? Future.value(const LibraryPage())
      : node.library(chatId, kind: kind, before: before, limit: limit);

  @override
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    String txn = '',
    bool silent = false,
    int scheduleAt = 0,
  }) => isLocalChat(chatId)
      ? _guard(() => _local.send(chatId, text, replyTo: replyTo, editOf: editOf, txn: txn))
      : node.send(chatId, text, replyTo: replyTo, editOf: editOf, txn: txn, silent: silent, scheduleAt: scheduleAt);

  @override
  Future<void> deleteMessage(String chatId, String eventId) =>
      isLocalChat(chatId) ? _guard(() => _local.deleteMessage(chatId, eventId)) : node.deleteMessage(chatId, eventId);

  @override
  Future<void> react(String chatId, String eventId, String key, {required bool on}) => isLocalChat(chatId)
      ? _guard(() => _local.react(chatId, eventId, key, on: on))
      : node.react(chatId, eventId, key, on: on);

  /// A device chat has no such question: its caps say what it takes (the caller falls back to them).
  @override
  Future<ReactionChoices> reactionChoices(String chatId) => isLocalChat(chatId)
      ? Future.error(const GatewayException('unsupported', 'A device chat answers from its caps.'))
      : node.reactionChoices(chatId);

  @override
  Future<MessageReaders> messageReaders(BridgedMessage message) =>
      isLocalChat(message.chatId) ? throw _nodeOnly : node.messageReaders(message);

  @override
  Future<void> markRead(String chatId) =>
      isLocalChat(chatId) ? _guard(() => _local.markRead(chatId)) : node.markRead(chatId);

  /// Local plugins have no way to send typing yet, so a device chat stays quiet.
  @override
  Future<void> typing(String chatId, {required bool on}) async {
    if (!isLocalChat(chatId)) await node.typing(chatId, on: on);
  }

  @override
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
  }) {
    if (!isLocalChat(chatId)) {
      return node.sendMedia(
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
    }
    return _guard(() => _local.sendMedia(chatId, bytes, name: name, mime: mime, caption: caption, replyTo: replyTo));
  }

  @override
  Future<BridgedChat> setAgentAccess(String chatId, bool allow) {
    // For a chat on this device "access" only means the person may ask an agent about it: an agent never reads the chat on its own,
    // it gets the messages shown with each question (`LocalAwareAgentApi`). The switch is kept on the device.
    if (isLocalChat(chatId)) return _guard(() => _local.setPrefs(chatId, agentAccess: allow));
    return node.setAgentAccess(chatId, allow);
  }

  /// Pin, mute and clear of a chat on this device stay on it.
  @override
  Future<ChatClearResult> clearChat(String chatId) async => isLocalChat(chatId)
      ? ChatClearResult(chat: await _guard(() => _local.setPrefs(chatId, clear: true)))
      : node.clearChat(chatId);

  @override
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted}) => isLocalChat(chatId)
      ? _guard(() => _local.setPrefs(chatId, pinned: pinned, muted: muted))
      : node.setChatPrefs(chatId, pinned: pinned, muted: muted);

  // Searching is the node's: a network that runs on this device alone (login `acct_…`) has none.
  @override
  Future<FindPage> find(
    String platform,
    String login,
    String kind,
    String query, {
    String cursor = '',
    int limit = 20,
    String media = '',
    String sort = '',
    bool check = false,
    int payStars = 0,
  }) => node.find(
    platform,
    login,
    kind,
    query,
    cursor: cursor,
    limit: limit,
    media: media,
    sort: sort,
    check: check,
    payStars: payStars,
  );

  @override
  Future<FoundPeek> peekFound(String platform, String login, String target) => node.peekFound(platform, login, target);

  @override
  Future<FoundPage> foundPage(
    String platform,
    String login,
    String target, {
    String tab = '',
    String cursor = '',
    bool hitsOnly = false,
  }) => node.foundPage(platform, login, target, tab: tab, cursor: cursor, hitsOnly: hitsOnly);

  @override
  Future<void> actOnFound(String platform, String login, String target, String act, {bool on = true}) =>
      node.actOnFound(platform, login, target, act, on: on);

  @override
  Future<Found> replyToFound(String platform, String login, String target, String text, {bool quote = false}) =>
      node.replyToFound(platform, login, target, text, quote: quote);

  @override
  Future<String> firstMessage(String platform, String login, String target, String text) =>
      node.firstMessage(platform, login, target, text);

  @override
  Future<String> joinFound(String platform, String login, String target) => node.joinFound(platform, login, target);

  @override
  Future<String> startFound(String platform, String login, String target) => node.startFound(platform, login, target);

  @override
  Future<ButtonResult> openFoundApp(String platform, String login, String target) =>
      node.openFoundApp(platform, login, target);

  @override
  Future<void> sponsorEvent(String platform, String login, String ad, String event) =>
      node.sponsorEvent(platform, login, ad, event);

  @override
  Future<List<KeptMessage>> searchKept(String query, {int limit = 20}) => node.searchKept(query, limit: limit);

  @override
  Future<void> forgetKept(String chatId) => node.forgetKept(chatId);

  @override
  Future<String> startDm(String platform, String login, String identifier) =>
      login.startsWith('acct_') ? Future.error(_nodeOnly) : node.startDm(platform, login, identifier);

  @override
  Future<String> startPoll(
    String chatId, {
    required String question,
    required List<String> answers,
    int maxSelections = 1,
    bool hidden = false,
  }) => isLocalChat(chatId)
      ? Future.error(_nodeOnly)
      : node.startPoll(chatId, question: question, answers: answers, maxSelections: maxSelections, hidden: hidden);

  @override
  Future<void> forward(String chatId, List<String> messageIds, String toChatId, {bool hideAuthor = false}) =>
      isLocalChat(chatId)
      ? Future.error(_nodeOnly)
      : node.forward(chatId, messageIds, toChatId, hideAuthor: hideAuthor);

  @override
  Future<List<ForwardResult>> forwardMany(
    String chatId,
    List<String> messageIds,
    List<String> targets, {
    bool hideAuthor = false,
    String comment = '',
  }) => isLocalChat(chatId) || targets.any(isLocalChat)
      ? Future.error(_nodeOnly)
      : node.forwardMany(chatId, messageIds, targets, hideAuthor: hideAuthor, comment: comment);

  @override
  Future<String> keepMedia(String mediaUrl, {String chat = ''}) =>
      chat.isNotEmpty && isLocalChat(chat) ? Future.error(_nodeOnly) : node.keepMedia(mediaUrl, chat: chat);

  @override
  Future<String> startThread(String chatId, String messageId, String name) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.startThread(chatId, messageId, name);

  @override
  Future<void> pinMessage(String chatId, String messageId, {required bool on}) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.pinMessage(chatId, messageId, on: on);

  @override
  Future<void> star(String chatId, String messageId, {required bool on}) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.star(chatId, messageId, on: on);

  @override
  Future<void> setDisappear(String chatId, int seconds) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.setDisappear(chatId, seconds);

  @override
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
  }) => isLocalChat(chatId)
      ? Future.error(_nodeOnly)
      : node.sendRich(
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

  @override
  Future<BridgedChat?> chat(String chatId) => isLocalChat(chatId) ? Future.value(null) : node.chat(chatId);

  @override
  Future<ButtonResult> pressButton(String chatId, String messageId, String button) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.pressButton(chatId, messageId, button);

  @override
  Future<void> vote(String chatId, String pollId, List<String> answers) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.vote(chatId, pollId, answers);

  // ── plugins and groups: the node's ──
  @override
  Future<List<PluginInfo>> plugins() => node.plugins();

  @override
  Future<Object?> pluginAction(String chatId, String messageId, String handler, Map<String, dynamic> data) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.pluginAction(chatId, messageId, handler, data);

  @override
  Future<Object?> composerEntries(String chatId) => isLocalChat(chatId)
      ? Future<Object?>.value(const <String, Object?>{'entries': <Object?>[]})
      : node.composerEntries(chatId);

  @override
  Future<GroupTypes> groupTypes(String platform) => node.groupTypes(platform);

  @override
  Future<PersonRef> resolvePerson(String platform, String login, String identifier) =>
      login.startsWith('acct_') ? Future.error(_nodeOnly) : node.resolvePerson(platform, login, identifier);

  @override
  Future<List<PersonRef>> contacts(String platform, String login) =>
      login.startsWith('acct_') ? Future.error(_nodeOnly) : node.contacts(platform, login);

  @override
  Future<List<PersonRef>> searchPeople(String platform, String login, String query) =>
      login.startsWith('acct_') ? Future.error(_nodeOnly) : node.searchPeople(platform, login, query);

  @override
  Future<String> uploadAvatar(Uint8List bytes, String mime) => node.uploadAvatar(bytes, mime);

  @override
  Future<NewGroup> createGroup({
    required String platform,
    required String login,
    required String type,
    required String name,
    String topic = '',
    String username = '',
    String avatarMxc = '',
    List<String> participants = const [],
    int disappearMs = 0,
  }) => login.startsWith('acct_')
      ? Future.error(_nodeOnly)
      : node.createGroup(
          platform: platform,
          login: login,
          type: type,
          name: name,
          topic: topic,
          username: username,
          avatarMxc: avatarMxc,
          participants: participants,
          disappearMs: disappearMs,
        );

  @override
  Future<GroupDetails> group(String chatId) => isLocalChat(chatId) ? Future.error(_nodeOnly) : node.group(chatId);

  @override
  Future<BridgedProfile> profile(String chatId, {String userId = ''}) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.profile(chatId, userId: userId);

  @override
  Future<GroupOutcome> editGroup(String chatId, {String? name, String? topic, String avatarMxc = ''}) =>
      isLocalChat(chatId)
      ? Future.error(_nodeOnly)
      : node.editGroup(chatId, name: name, topic: topic, avatarMxc: avatarMxc);

  @override
  Future<GroupOutcome> addMember(String chatId, String user) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.addMember(chatId, user);

  @override
  Future<GroupOutcome> removeMember(String chatId, String user) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.removeMember(chatId, user);

  @override
  Future<GroupOutcome> setRole(String chatId, String user, {required bool admin}) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.setRole(chatId, user, admin: admin);

  @override
  Future<GroupOutcome> leaveGroup(String chatId) =>
      isLocalChat(chatId) ? Future.error(_nodeOnly) : node.leaveGroup(chatId);

  // ── media ──
  @override
  String? mediaUrl(String relative, {String chat = ''}) {
    // A plugin hands an address the device can show itself (https or data:); anything else is the node's own file.
    if (isLocalChat(chat) || relative.startsWith('data:') || relative.startsWith('https://')) return relative;
    return node.mediaUrl(relative, chat: chat);
  }

  // ── live ──
  @override
  Stream<GatewayEvent> events() {
    // ignore: close_sinks
    late final StreamController<GatewayEvent> c;
    StreamSubscription<GatewayEvent>? n;
    StreamSubscription<GatewayEvent>? l;
    void bind() {
      unawaited(l?.cancel());
      l = hub.engine?.events.listen(c.add);
    }

    c = StreamController<GatewayEvent>(
      onListen: () {
        n = node.events().listen(c.add, onError: c.addError, onDone: () {});
        bind();
        hub.addListener(bind);
      },
      onCancel: () async {
        hub.removeListener(bind);
        await n?.cancel();
        await l?.cancel();
      },
    );
    return c.stream;
  }
}
