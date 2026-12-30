import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../core/l10n/l10n.dart';
import '../../core/live/live_connection.dart';
import '../../core/live/live_event.dart';
import '../../core/live/live_reader.dart';
import '../../core/network/api_client.dart';
import '../../domain/models/gateway_exception.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_find.dart';
import '../../domain/models/messenger_group.dart';
import '../../domain/models/messenger_json.dart';
import '../../domain/models/messenger_login.dart';
import '../../domain/models/messenger_message.dart';
import '../../domain/models/reaction_choices.dart';
import '../../domain/models/receipt.dart';
import 'messenger_api.dart';
import 'remote_browser.dart' show windowUrl;

/// The messenger features of the Decillion node, as the app uses them.
///
/// Every call is one signed action of the node's `messenger` namespace, made with the same client (and so
/// the same identity) as every other call of the app: there is no second server to sign in to, and no
/// homeserver, bridge or secret that ever reaches the app. The node reads a person's other messengers into
/// the same chat list as their Decillion chats, runs the plugins that draw what each network adds to a
/// message, and keeps what the person opens as files of theirs.
class NodeMessengerApi implements MessengerApi, CachedMessengerReads, MessengerFinder, ChatSearcher {
  NodeMessengerApi(this._client, this._live);

  final BuddyApiClient _client;
  final LiveConnection _live;

  static const _ns = 'messenger';

  /// A wait for a call that talks to a network (a bridge, a login) can be long.
  static const _slow = Duration(seconds: 70);

  /// The node answers a refusal as `{error: "CODE: words", code: "CODE"}`: the words are for the person.
  static final _codePrefix = RegExp(r'^[A-Z][A-Z_]+: ');

  GatewayException _wrap(ApiException e) {
    final code = switch (e.code) {
      'NETWORK' => 'network',
      'TIMEOUT' => 'timeout',
      'UNAUTHENTICATED' => 'unauthenticated',
      _ => e.code.toLowerCase(),
    };
    return GatewayException(code, e.message.replaceFirst(_codePrefix, ''), status: e.status);
  }

  Future<Map<String, dynamic>> _call(String action, [Map<String, dynamic> body = const {}, Duration? timeout]) async {
    try {
      final resp = await _client.call(_ns, action, body: body, requestTimeout: timeout);
      final b = resp.body;
      return b is Map ? b.cast<String, dynamic>() : <String, dynamic>{};
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<bool> available() async {
    try {
      final j = await _call('status');
      return j['enabled'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<MessengerPlatform>> platforms() async {
    final j = await _call('platforms', const {}, _slow);
    return [
      for (final p in (j['platforms'] as List? ?? const []))
        if (p is Map) MessengerPlatform.fromJson(p.cast()),
    ];
  }

  @override
  Future<LoginStep> startLogin(String platform, String flow, {bool local = false}) async {
    final j = await _call('login_start', {'platform': platform, 'flow': flow}, _slow);
    return LoginStep.fromJson((j['step'] as Map).cast(), platform: '${j['platform']}');
  }

  /// Logins the person left: their waiting calls stop at the next turn.
  final Set<String> _left = {};

  @override
  Future<LoginStep> loginStep(
    String process,
    String stepId,
    String type,
    Map<String, dynamic> data, {
    String paste = '',
    String browser = '',
  }) async {
    // A step can take as long as a person takes (typing a code into another app), so it is
    // asked for in short calls: the node answers "pending" and the same call is made again.
    // A call lost on the way (a phone's browser in the background, a proxy) is made again too:
    // the node keeps the step going and joins it.
    final deadline = DateTime.now().add(const Duration(minutes: 30));
    var lost = 0;
    while (true) {
      if (_left.contains(process)) throw GatewayException('cancelled', appL10n.theLoginWasStopped);
      try {
        final j = await _call('login_step', {
          'process': process,
          'step_id': stepId,
          'type': type,
          'data': data,
          if (paste.isNotEmpty) 'paste': paste,
          if (browser.isNotEmpty) 'browser': browser,
        }, _slow);
        lost = 0;
        if (j['pending'] == true) {
          if (DateTime.now().isAfter(deadline)) {
            throw GatewayException('timeout', appL10n.thisTookTooLongStartAgain, status: 504);
          }
          continue;
        }
        // What was pasted could not be read: nothing reached the network and the login goes on.
        if (j['bad_input'] != null) throw GatewayException('bad_input', '${j['bad_input']}', status: 400);
        return LoginStep.fromJson((j['step'] as Map).cast(), platform: '${j['platform']}');
      } on GatewayException catch (e) {
        final lostCall = e.code == 'network' || (e.code == 'timeout' && e.status == 504);
        if (lostCall && lost < 8 && DateTime.now().isBefore(deadline)) {
          lost++;
          await Future<void>.delayed(Duration(milliseconds: 500 * lost));
          continue;
        }
        rethrow;
      }
    }
  }

  @override
  Future<BrowserSession> browserStart(String process, {required int width, required int height}) async {
    final j = await _call('browser_start', {'process': process, 'w': width, 'h': height}, const Duration(seconds: 45));
    return BrowserSession.fromJson(j, windowUrl(_client.baseUrl, '${j['path']}', '${j['ticket']}'));
  }

  /// One question to an agent about a chat on this device, with the messages the person chose (read on the device, sent now).
  Future<({String runId, String status, String agentName})> localAgentAsk(
    String chat,
    String instruction,
    String agent,
    List<Map<String, Object?>> messages, {
    bool computer = true,
    bool memory = true,
    String submission = '',
  }) async {
    final j = await _call('local_agent_ask', {
      'chat': chat,
      'instruction': instruction,
      if (agent.isNotEmpty) 'agent': agent,
      'messages': messages,
      'computer': computer,
      'memory': memory,
      if (submission.isNotEmpty) 'submission': submission,
    }, _slow);
    final who = j['agent'] is Map ? '${(j['agent'] as Map)['name']}' : '';
    return (runId: '${j['run_id']}', status: '${j['status']}', agentName: who);
  }

  // ── local mode: what the node does for a chat that lives on the person's device ──

  /// A request a web plugin cannot make itself (it needs `Cookie` or `Referer`): the node makes it as the plugin wrote it. It sees the request and answer and stores none of it.
  Future<({int status, Map<String, String> headers, Uint8List body})> relayFetch(
    String url,
    String method,
    Map<String, String> headers,
    Uint8List? body,
  ) async {
    final j = await _call('relay_fetch', {
      'url': url,
      'method': method,
      'headers': headers,
      if (body != null) 'body_b64': base64Encode(body),
    }, const Duration(seconds: 45));
    return (
      status: (j['status'] as num?)?.toInt() ?? 0,
      headers: {for (final e in ((j['headers'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      body: base64Decode('${j['body_b64'] ?? ''}'),
    );
  }

  /// For a site that answers only a real browser (claude.ai): the node keeps a browser signed in for the person and makes the request from
  /// inside the site's own page. It keeps the session until [browserForget], and sees every request and answer.
  Future<({int status, String body, String contentType})> browserFetch(
    String site,
    String method,
    String path, {
    Map<String, String> headers = const {},
    String? body,
    String? accept,
    String? session,
  }) async {
    final j = await _call('browser_fetch', {
      'site': site,
      'method': method,
      'path': path,
      if (headers.isNotEmpty) 'headers': headers,
      'body': ?body,
      'accept': ?accept,
      'session': ?session,
    }, const Duration(seconds: 130));
    return (
      status: (j['status'] as num?)?.toInt() ?? 0,
      body: '${j['body'] ?? ''}',
      contentType: '${j['content_type'] ?? ''}',
    );
  }

  /// Stops the person's kept browser for a site and deletes its session from the node.
  Future<void> browserForget(String site) async {
    await _call('browser_forget', {'site': site}, const Duration(seconds: 30));
  }

  /// The room entries of the person's on-device chats (an opaque id, the network, the kind, the activity to the minute, a sealed title). An older node answers `unknown action`: local chats work without it.
  Future<List<Map<String, dynamic>>> localRoomsSync(List<Map<String, Object?>> upsert, List<String> remove) async {
    final j = await _call('local_rooms_sync', {'upsert': upsert, 'remove': remove});
    return [
      for (final r in (j['rooms'] as List? ?? const []))
        if (r is Map) r.cast<String, dynamic>(),
    ];
  }

  Future<List<Map<String, dynamic>>> localRooms() async {
    final j = await _call('local_rooms');
    return [
      for (final r in (j['rooms'] as List? ?? const []))
        if (r is Map) r.cast<String, dynamic>(),
    ];
  }

  /// A local-mode sign-in done in the node's browser: the node signs in and reads the session; [browserHandoff] gives the values once and the node forgets them.
  Future<BrowserSession> browserHandoffStart(
    Map<String, dynamic> step, {
    required int width,
    required int height,
  }) async {
    final j = await _call('browser_handoff_start', {
      'step': step,
      'w': width,
      'h': height,
    }, const Duration(seconds: 45));
    return BrowserSession.fromJson(j, windowUrl(_client.baseUrl, '${j['path']}', '${j['ticket']}'));
  }

  Future<Map<String, String>> browserHandoff(String process, String session) async {
    final j = await _call('browser_handoff', {'process': process, 'session': session}, const Duration(seconds: 30));
    return {
      for (final e in ((j['values'] as Map?) ?? const {}).entries)
        if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value as String,
    };
  }

  Future<void> browserHandoffCancel(String process) async {
    await _call('browser_handoff', {'process': process, 'cancel': true});
  }

  @override
  Future<void> cancelLogin(String process) async {
    _left.add(process);
    await _call('login_cancel', {'process': process});
  }

  @override
  Future<void> logout(String platform, String loginId) async {
    await _call('logout', {'platform': platform, 'login': loginId}, _slow);
  }

  @override
  Future<void> setAgentsOutside(String platform, String loginId, {required bool on}) async {
    await _call('login_agents', {'platform': platform, 'login': loginId, 'on': on});
  }

  @override
  Future<PlatformSync> syncPlatform(String platform) async =>
      PlatformSync.fromJson(await _call('platform_sync', {'platform': platform}, _slow));

  @override
  Future<List<BridgedChat>> chats() async {
    final j = await _call('chats');
    return [
      for (final c in (j['chats'] as List? ?? const []))
        if (c is Map) BridgedChat.fromJson(c.cast()),
    ];
  }

  @override
  Future<List<BridgedChat>?> cachedChats() async {
    final r = await _client.peek(_ns, 'chats');
    final j = r?.body;
    if (j is! Map) return null;
    return [
      for (final c in (j['chats'] as List? ?? const []))
        if (c is Map) BridgedChat.fromJson(c.cast()),
    ];
  }

  @override
  Future<HistoryPage?> cachedHistory(String chatId, {int limit = 40}) async {
    final r = await _client.peek(_ns, 'history', body: {'chat': chatId, 'limit': limit});
    final j = r?.body;
    if (j is! Map) return null;
    return (
      messages: [
        for (final m in (j['messages'] as List? ?? const []))
          if (m is Map) BridgedMessage.fromJson(m.cast()),
      ],
      next: '${j['next'] ?? ''}',
      readMark: messengerInt(j['read_mark']),
    );
  }

  @override
  Future<HistoryPage> history(String chatId, {String before = '', int limit = 40}) async {
    final j = await _call('history', {'chat': chatId, 'limit': limit, if (before.isNotEmpty) 'before': before}, _slow);
    return (
      messages: [
        for (final m in (j['messages'] as List? ?? const []))
          if (m is Map) BridgedMessage.fromJson(m.cast()),
      ],
      next: '${j['next'] ?? ''}',
      readMark: messengerInt(j['read_mark']),
    );
  }

  @override
  Future<LibraryPage> library(String chatId, {String kind = 'all', String before = '', int limit = 60}) async {
    final j = await _call('library', {
      'chat': chatId,
      'kind': kind,
      'limit': limit,
      if (before.isNotEmpty) 'before': before,
    }, _slow);
    return LibraryPage(
      items: [
        for (final m in (j['items'] as List? ?? const []))
          if (m is Map) LibraryItem.fromJson(m.cast()),
      ],
      next: '${j['next'] ?? ''}',
      counts: {
        for (final e in ((j['counts'] as Map?) ?? const {}).entries)
          '${e.key}': (e.value is num) ? (e.value as num).toInt() : 0,
      },
    );
  }

  @override
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    String txn = '',
    bool silent = false,
    int scheduleAt = 0,
  }) async {
    final j = await _call('send', {
      'chat': chatId,
      'text': text,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (editOf.isNotEmpty) 'edit_of': editOf,
      if (txn.isNotEmpty) 'txn': txn,
      if (silent) 'silent': true,
      if (scheduleAt > 0) 'schedule_at': scheduleAt,
    }, _slow);
    return '${j['event_id']}';
  }

  @override
  Future<void> deleteMessage(String chatId, String eventId) async {
    await _call('delete', {'chat': chatId, 'event': eventId}, _slow);
  }

  @override
  Future<void> react(String chatId, String eventId, String key, {required bool on}) async {
    await _call('react', {'chat': chatId, 'event': eventId, 'key': key, 'on': on}, _slow);
  }

  @override
  Future<ReactionChoices> reactionChoices(String chatId) async =>
      ReactionChoices.fromJson(await _call('reactions', {'chat': chatId}, _slow));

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
  }) async {
    final j = await _call('send_media', {
      'chat': chatId,
      'name': name,
      'mime': mime,
      'data': base64Encode(bytes),
      if (caption.isNotEmpty) 'caption': caption,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (voice) 'voice': true,
      if (width > 0) 'width': width,
      if (height > 0) 'height': height,
      if (durationMs > 0) 'duration_ms': durationMs,
      if (silent) 'silent': true,
      if (scheduleAt > 0) 'schedule_at': scheduleAt,
      if (viewOnce) 'view_once': true,
      if (videoNote) 'video_note': true,
    }, const Duration(minutes: 3));
    return '${j['event_id'] ?? ''}';
  }

  @override
  Future<String> startPoll(
    String chatId, {
    required String question,
    required List<String> answers,
    int maxSelections = 1,
    bool hidden = false,
  }) async {
    final j = await _call('poll_start', {
      'chat': chatId,
      'question': question,
      'answers': answers,
      'max_selections': maxSelections,
      'hidden': hidden,
    }, _slow);
    return '${j['id'] ?? ''}';
  }

  @override
  Future<void> vote(String chatId, String pollId, List<String> answers) async {
    await _call('poll_vote', {'chat': chatId, 'poll': pollId, 'answers': answers}, _slow);
  }

  @override
  Future<void> forward(String chatId, List<String> messageIds, String toChatId, {bool hideAuthor = false}) async {
    await _call('forward', {
      'chat': chatId,
      'messages': messageIds,
      'to': toChatId,
      if (hideAuthor) 'hide_author': true,
    }, _slow);
  }

  @override
  Future<List<ForwardResult>> forwardMany(
    String chatId,
    List<String> messageIds,
    List<String> targets, {
    bool hideAuthor = false,
    String comment = '',
  }) async {
    final j = await _call('forward', {
      'chat': chatId,
      'messages': messageIds,
      'targets': targets,
      if (hideAuthor) 'hide_author': true,
      if (comment.trim().isNotEmpty) 'comment': comment.trim(),
    }, _slow);
    return [
      for (final r in (j['results'] as List? ?? const []))
        if (r is Map) ForwardResult.fromJson(r.cast()),
    ];
  }

  @override
  Future<String> keepMedia(String mediaUrl, {String chat = ''}) async {
    final j = await _call('media_open', {'token': mediaUrl, if (chat.isNotEmpty) 'chat': chat}, _slow);
    final f = j['file'];
    return f is Map ? '${f['id'] ?? ''}' : '';
  }

  @override
  Future<String> startThread(String chatId, String messageId, String name) async {
    final j = await _call('thread_start', {'chat': chatId, 'message': messageId, 'name': name}, _slow);
    return '${j['chat'] ?? ''}';
  }

  @override
  Future<void> pinMessage(String chatId, String messageId, {required bool on}) async {
    await _call('pin_message', {'chat': chatId, 'message': messageId, 'on': on}, _slow);
  }

  @override
  Future<void> star(String chatId, String messageId, {required bool on}) async {
    await _call('star', {'chat': chatId, 'message': messageId, 'on': on}, _slow);
  }

  @override
  Future<void> setDisappear(String chatId, int seconds) async {
    await _call('disappear', {'chat': chatId, 'seconds': seconds}, _slow);
  }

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
  }) async {
    final j = await _call('send_rich', {
      'chat': chatId,
      'kind': kind,
      'lat': lat,
      'lng': lng,
      'name': name,
      'address': address,
      'phone': phone,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (silent) 'silent': true,
    }, _slow);
    return '${j['event_id'] ?? ''}';
  }

  @override
  Future<BridgedChat?> chat(String chatId) async {
    final j = await _call('chat', {'chat': chatId});
    final c = j['chat'];
    return c is Map ? BridgedChat.fromJson(c.cast<String, dynamic>()) : null;
  }

  @override
  Future<ButtonResult> pressButton(String chatId, String messageId, String button) async {
    final j = await _call('button_press', {'chat': chatId, 'message': messageId, 'button': button}, _slow);
    return ButtonResult.fromJson(j);
  }

  @override
  Future<void> markRead(String chatId) async {
    await _call('read', {'chat': chatId});
  }

  @override
  Future<MessageReaders> messageReaders(BridgedMessage message) async {
    final j = await _call('message_readers', {
      'chat': message.chatId,
      'event': message.id,
      'mark': message.place,
    }, _slow);
    return MessageReaders([
      for (final r in (j['readers'] as List? ?? const []))
        if (r is Map && !messengerBool(r['me']))
          MessageReader(
            id: messengerStr(r['id']),
            name: messengerStr(r['name']),
            avatar: messengerStr(r['avatar']),
            at: switch (messengerInt(r['at'])) {
              final ms when ms > 0 => DateTime.fromMillisecondsSinceEpoch(ms),
              _ => null,
            },
          ),
    ], complete: j['complete'] != false);
  }

  @override
  Future<void> typing(String chatId, {required bool on}) async {
    await _call('typing', {'chat': chatId, 'typing': on});
  }

  @override
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted}) async {
    if (pinned != null) await _call(pinned ? 'chat_pin' : 'chat_unpin', {'chat': chatId});
    if (muted != null) await _call(muted ? 'chat_mute' : 'chat_unmute', {'chat': chatId});
  }

  @override
  Future<ChatClearResult> clearChat(String chatId) async {
    final j = await _call('chat_clear', {'chat': chatId});
    _forget(chatId);
    final c = j['chat'];
    final chat = c is Map
        ? BridgedChat.fromJson(c.cast<String, dynamic>())
        : BridgedChat.fromJson((await _call('chat', {'chat': chatId}))['chat'] as Map<String, dynamic>);
    return ChatClearResult(
      chat: chat,
      scope: j['scope'] == 'network' ? 'network' : 'device',
      removed: j['removed'] == true,
    );
  }

  @override
  Future<BridgedChat> setAgentAccess(String chatId, bool allow) async {
    final j = await _call('agent_access', {'chat': chatId, 'allow': allow});
    return BridgedChat.fromJson((j['chat'] as Map).cast());
  }

  @override
  Future<String> startDm(String platform, String login, String identifier) async {
    final j = await _call('chat_start', {
      'platform': platform,
      'identifier': identifier,
      if (login.isNotEmpty) 'login': login,
    }, _slow);
    return '${j['chat_id']}';
  }

  // ── searching the networks (Explore) ──

  static Map<String, dynamic> _at(String platform, String login) => {
    'platform': platform,
    if (login.isNotEmpty) 'login': login,
  };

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
  }) async {
    final j = await _call('find', {
      ..._at(platform, login),
      'kind': kind,
      'query': query,
      'limit': limit,
      if (cursor.isNotEmpty) 'cursor': cursor,
      if (media.isNotEmpty) 'media': media,
      if (sort.isNotEmpty) 'sort': sort,
      if (check) 'check': true,
      if (payStars > 0) 'pay_stars': payStars,
    }, const Duration(seconds: 40));
    return FindPage.fromJson(j);
  }

  @override
  Future<FoundPeek> peekFound(String platform, String login, String target) async {
    final j = await _call('peek', {..._at(platform, login), 'target': target}, _slow);
    return FoundPeek(
      chat: BridgedChat.fromJson((j['chat'] as Map? ?? const {}).cast()),
      profile: j['profile'] is Map ? BridgedProfile.fromJson((j['profile'] as Map).cast()) : null,
      joined: j['joined'] == true,
      canJoin: j['can_join'] == true,
      canRead: j['can_read'] == true,
    );
  }

  @override
  Future<FoundPage> foundPage(
    String platform,
    String login,
    String target, {
    String tab = '',
    String cursor = '',
    bool hitsOnly = false,
  }) async => FoundPage.fromJson(
    await _call('page', {
      ..._at(platform, login),
      'target': target,
      if (tab.isNotEmpty) 'tab': tab,
      if (cursor.isNotEmpty) 'cursor': cursor,
      if (hitsOnly) 'hits': true,
    }, _slow),
  );

  @override
  Future<void> actOnFound(String platform, String login, String target, String act, {bool on = true}) async {
    await _call('page_act', {..._at(platform, login), 'target': target, 'act': act, 'on': on}, _slow);
  }

  @override
  Future<Found> replyToFound(String platform, String login, String target, String text, {bool quote = false}) async =>
      Found.fromJson(
        await _call('page_reply', {
          ..._at(platform, login),
          'target': target,
          'text': text,
          if (quote) 'quote': true,
        }, _slow),
      );

  @override
  Future<String> firstMessage(String platform, String login, String target, String text) async =>
      '${(await _call('first_message', {..._at(platform, login), 'target': target, 'text': text}, _slow))['chat_id'] ?? ''}';

  @override
  Future<String> joinFound(String platform, String login, String target) async =>
      '${(await _call('join', {..._at(platform, login), 'target': target}, _slow))['chat_id'] ?? ''}';

  @override
  Future<String> startFound(String platform, String login, String target) async =>
      '${(await _call('chat_start', {..._at(platform, login), 'found': target}, _slow))['chat_id'] ?? ''}';

  @override
  Future<ButtonResult> openFoundApp(String platform, String login, String target) async =>
      ButtonResult.fromJson(await _call('app_open', {..._at(platform, login), 'target': target}, _slow));

  @override
  Future<void> sponsorEvent(String platform, String login, String ad, String event) async {
    await _call('sponsor', {..._at(platform, login), 'ad': ad, 'event': event});
  }

  @override
  Future<List<KeptMessage>> searchKept(String query, {int limit = 20}) async {
    final account = _client.session?.accountId;
    final cache = _client.cache;
    if (account == null || cache == null) return const [];
    return [
      for (final (chat, m) in await cache.searchMessenger(account, query, limit: limit))
        KeptMessage(chat, BridgedMessage.fromJson(m)),
    ];
  }

  @override
  Future<void> forgetKept(String chatId) async {
    final account = _client.session?.accountId;
    if (account != null) await _client.cache?.forgetMessengerChat(account, chatId);
  }

  // ── plugins ──

  @override
  Future<List<PluginInfo>> plugins() async {
    final j = await _call('plugins');
    return [
      for (final p in (j['plugins'] as List? ?? const []))
        if (p is Map) PluginInfo.fromJson(p.cast()),
    ];
  }

  @override
  Future<Object?> pluginAction(String chatId, String messageId, String handler, Map<String, dynamic> data) =>
      _call('plugin_action', {'chat': chatId, 'message': messageId, 'handler': handler, 'data': data});

  @override
  Future<Object?> composerEntries(String chatId) async => (await _call('composer', {'chat': chatId}))['entries'];

  // ── groups ──

  @override
  Future<GroupTypes> groupTypes(String platform) async =>
      GroupTypes.fromJson(await _call('group_types', {'platform': platform}));

  @override
  Future<PersonRef> resolvePerson(String platform, String login, String identifier) async {
    final j = await _call('group_resolve', {
      'platform': platform,
      'identifier': identifier,
      if (login.isNotEmpty) 'login': login,
    }, _slow);
    return PersonRef.fromJson((j['contact'] as Map).cast());
  }

  @override
  Future<List<PersonRef>> contacts(String platform, String login) async {
    final j = await _call('contacts', {'platform': platform, if (login.isNotEmpty) 'login': login}, _slow);
    return [
      for (final c in (j['contacts'] as List? ?? const []))
        if (c is Map) PersonRef.fromJson(c.cast()),
    ];
  }

  @override
  Future<List<PersonRef>> searchPeople(String platform, String login, String query) async {
    final j = await _call('search', {
      'platform': platform,
      'query': query,
      if (login.isNotEmpty) 'login': login,
    }, _slow);
    return [
      for (final c in (j['results'] as List? ?? const []))
        if (c is Map) PersonRef.fromJson(c.cast()),
    ];
  }

  @override
  Future<String> uploadAvatar(Uint8List bytes, String mime) async {
    final j = await _call('avatar_upload', {'mime': mime, 'data': base64Encode(bytes)}, _slow);
    return '${j['mxc'] ?? ''}';
  }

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
  }) async {
    final j = await _call('group_create', {
      'platform': platform,
      if (login.isNotEmpty) 'login': login,
      'type': type,
      'name': name,
      if (topic.isNotEmpty) 'topic': topic,
      if (username.isNotEmpty) 'username': username,
      if (avatarMxc.isNotEmpty) 'avatar_mxc': avatarMxc,
      'participants': participants,
      if (disappearMs > 0) 'disappear_ms': disappearMs,
    }, _slow);
    return NewGroup.fromJson(j);
  }

  @override
  Future<GroupDetails> group(String chatId) async =>
      GroupDetails.fromJson(await _call('group', {'chat': chatId}, _slow));

  @override
  Future<BridgedProfile> profile(String chatId, {String userId = ''}) async =>
      BridgedProfile.fromJson(await _call('profile', {'chat': chatId, if (userId.isNotEmpty) 'user': userId}, _slow));

  @override
  Future<ChatMatches> searchChat(String chatId, String query, {String cursor = ''}) async => ChatMatches.fromJson(
    await _call('chat_search', {
      'chat': chatId,
      'query': query,
      'limit': 30,
      if (cursor.isNotEmpty) 'cursor': cursor,
    }, _slow),
  );

  @override
  Future<MemberPage> searchMembers(String chatId, String query, {String cursor = ''}) async => MemberPage.fromJson(
    await _call('members', {
      'chat': chatId,
      'query': query,
      'limit': 50,
      if (cursor.isNotEmpty) 'cursor': cursor,
    }, _slow),
  );

  @override
  Future<GroupOutcome> editGroup(String chatId, {String? name, String? topic, String avatarMxc = ''}) async =>
      GroupOutcome.fromJson(
        await _call('group_edit', {
          'chat': chatId,
          'name': ?name,
          'topic': ?topic,
          if (avatarMxc.isNotEmpty) 'avatar_mxc': avatarMxc,
        }, _slow),
      );

  @override
  Future<GroupOutcome> addMember(String chatId, String user) async =>
      GroupOutcome.fromJson(await _call('member_add', {'chat': chatId, 'user': user}, _slow));

  @override
  Future<GroupOutcome> removeMember(String chatId, String user) async =>
      GroupOutcome.fromJson(await _call('member_remove', {'chat': chatId, 'user': user}, _slow));

  @override
  Future<GroupOutcome> setRole(String chatId, String user, {required bool admin}) async => GroupOutcome.fromJson(
    await _call('member_role', {'chat': chatId, 'user': user, 'role': admin ? 'admin' : 'member'}, _slow),
  );

  @override
  Future<GroupOutcome> leaveGroup(String chatId) async {
    final out = GroupOutcome.fromJson(await _call('group_leave', {'chat': chatId}, _slow));
    _forget(chatId);
    return out;
  }

  void _forget(String chatId) {
    final account = _client.session?.accountId;
    if (account != null) unawaited(_client.cache?.forgetMessengerChat(account, chatId));
  }

  // ── media ──

  /// Where a Decillion file's bytes are read from. The session rides in the address, as it does for
  /// every other picture and player of the app, because an image or a player cannot sign a request.
  String _fileUrl(String id) {
    final token = _client.session?.token ?? '';
    final base = '${_client.baseUrl}/v1/files/$id/content';
    return token.isEmpty ? base : '$base?token=${Uri.encodeQueryComponent(token)}';
  }

  static String _tokenOf(String relative) => relative.startsWith('media/') ? relative.substring(6) : relative;

  /// A chat's media is streamed by the node from its network each time it loads (`/v1/messenger/media/{token}`): nothing is
  /// stored, so there is nothing to open first. The session rides in the address, as it does for every other picture and player.
  String _streamUrl(String relative) {
    final token = _client.session?.token ?? '';
    final base = '${_client.baseUrl}/v1/messenger/media/${Uri.encodeComponent(_tokenOf(relative))}';
    return token.isEmpty ? base : '$base?token=${Uri.encodeQueryComponent(token)}';
  }

  @override
  String? mediaUrl(String relative, {String chat = ''}) {
    if (relative.isEmpty) return null;
    if (relative.startsWith(BridgedChat.avatarFilePrefix)) {
      return _fileUrl(relative.substring(BridgedChat.avatarFilePrefix.length));
    }
    return _streamUrl(relative);
  }

  /// Forgets what was opened (on sign-out).
  void reset() {
    _left.clear();
  }

  // ── live ──

  /// The person's messenger feed: a `snapshot` of the chats first, then what changes. The live
  /// connection brings the changes themselves; `messenger.updates` is only read for the snapshot and
  /// when something was missed.
  @override
  Stream<GatewayEvent> events() {
    late final StreamController<GatewayEvent> out;
    LiveReader? reader;
    var cursor = '';

    void apply(Map<String, dynamic> news, DateTime askedAt) {
      if (out.isClosed) return;
      cursor = '${news['cursor'] ?? cursor}';
      if (news['reset'] == true) {
        out.add(
          GatewayEvent(
            'snapshot',
            askedAt: askedAt,
            snapshot: [
              for (final c in (news['chats'] as List? ?? const []))
                if (c is Map) BridgedChat.fromJson(c.cast()),
            ],
          ),
        );
      }
      for (final e in (news['events'] as List? ?? const [])) {
        if (e is Map) out.add(_event(e.cast()));
      }
    }

    Future<void> catchUp() async {
      final askedAt = DateTime.now();
      try {
        apply(await _call('updates', {if (cursor.isNotEmpty) 'cursor': cursor}), askedAt);
      } on GatewayException catch (e) {
        // Whoever follows starts again, later.
        reader?.close();
        if (out.isClosed) return;
        out.addError(e);
        unawaited(out.close());
      }
    }

    out = StreamController(
      onListen: () {
        reader = LiveReader(
          _live,
          const LiveInterest({'messenger'}),
          catchUp,
          unheard: const Duration(seconds: 3),
          take: (event) {
            if (cursor.isEmpty || event.data['from'] != cursor) return false;
            apply(event.data, DateTime.now());
            return true;
          },
        );
        unawaited(reader!.refresh());
      },
      onCancel: () => reader?.close(),
    );
    return out.stream;
  }

  GatewayEvent _event(Map<String, dynamic> e) {
    // What arrives live is kept with the chat's cached history, so the history is current when offline.
    final account = _client.session?.accountId;
    final msg = e['message'];
    if (account != null && msg is Map) {
      unawaited(_client.cache?.noteLiveMessenger(account, '${e['chat_id'] ?? msg['chat_id'] ?? ''}', msg));
    }
    return GatewayEvent.parse('', e);
  }
}
