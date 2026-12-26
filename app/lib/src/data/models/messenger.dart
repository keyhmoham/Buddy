/// The unified shapes the Decillion node's `messenger` actions speak, for every
/// network alike. What differs between networks is data in these (a chat's
/// [BridgedCaps], a platform's flows), never a different type.
library;

import '../../core/l10n/l10n.dart';
import 'messenger_find.dart';

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
bool _bool(Object? v) => v == true;
String _str(Object? v) => v is String ? v : (v == null ? '' : '$v');
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) => v is List
    ? [for (final e in v) if (e is Map) f(e.cast<String, dynamic>())]
    : <T>[];

/// Thrown for an error answer of the node's messenger actions (or of the payments gateway). [source] is `bridge` when the
/// network's own bridge said it: its [code] then tells a person why (a wrong
/// phone number, a bad code).
class GatewayException implements Exception {
  const GatewayException(this.code, this.message, {this.status = 0, this.source = ''});
  final String code;
  final String message;
  final int status;
  final String source;

  bool get isExpiredSession => code == 'session_expired' || code == 'unauthenticated';
  bool get isUnavailable => status == 0 || status == 404 || status >= 502;

  @override
  String toString() => appL10n.gatewayexception(status, code, message);
}

// ── platforms and logins ─────────────────────────────────────────────────────

class LoginFlow {
  const LoginFlow({required this.id, required this.name, this.description = ''});
  final String id;
  final String name;
  final String description;
  factory LoginFlow.fromJson(Map<String, dynamic> j) =>
      LoginFlow(id: _str(j['id']), name: _str(j['name']), description: _str(j['description']));
}

class MessengerLogin {
  const MessengerLogin({
    required this.id,
    required this.name,
    required this.state,
    this.platform = '',
    this.phone = '',
    this.email = '',
    this.username = '',
  });
  final String id;
  final String name;

  /// CONNECTED, CONNECTING, TRANSIENT_DISCONNECT, BAD_CREDENTIALS, …
  final String state;
  final String platform;
  final String phone;
  final String email;
  final String username;

  bool get connected => state == 'CONNECTED';
  bool get needsAttention => state == 'BAD_CREDENTIALS' || state == 'UNKNOWN_ERROR' || state == 'LOGGED_OUT';

  /// What to call the account: its name, else whatever identifies it.
  String get label => [name, username, phone, email, id].firstWhere((s) => s.isNotEmpty);

  factory MessengerLogin.fromJson(Map<String, dynamic> j, {String platform = ''}) => MessengerLogin(
        id: _str(j['id']),
        name: _str(j['name']),
        state: _str(j['state']),
        platform: _str(j['platform']).isEmpty ? platform : _str(j['platform']),
        phone: _str(j['phone']),
        email: _str(j['email']),
        username: _str(j['username']),
      );
}

class StartChatInfo {
  const StartChatInfo({this.supported = false, this.kind = '', this.hint = '', this.example = ''});
  final bool supported;
  final String kind;
  final String hint;
  final String example;
  factory StartChatInfo.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return StartChatInfo(
        supported: _bool(j['supported']), kind: _str(j['kind']), hint: _str(j['hint']), example: _str(j['example']));
  }
}

/// One network as the gateway lists it.
class MessengerPlatform {
  const MessengerPlatform({
    required this.id,
    required this.name,
    required this.state,
    required this.support,
    this.reason = '',
    this.requires = const [],
    this.startChat = const StartChatInfo(),
    this.webview = false,
    this.groups = const GroupSupport(),
    this.flows = const [],
    this.logins = const [],
    this.error = '',
    this.onDevice = false,
    this.finds = const [],
  });
  final String id;
  final String name;

  /// A network whose client runs on this device (local mode), not on the node.
  final bool onDevice;

  /// up, down, error, disabled or unsupported.
  final String state;

  /// supported, experimental or unsupported.
  final String support;
  final String reason;
  final List<String> requires;
  final StartChatInfo startChat;
  final bool webview;

  /// What a person can change about a group of this network (what its bridge takes).
  final GroupSupport groups;
  final List<LoginFlow> flows;
  final List<MessengerLogin> logins;
  final String error;

  /// What the network can be searched for from Explore. Empty when the node cannot search it.
  final List<FindOffer> finds;

  bool get isUp => state == 'up';
  bool get canLogin => isUp && flows.isNotEmpty;

  factory MessengerPlatform.fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    return MessengerPlatform(
      id: id,
      name: _str(j['name']),
      state: _str(j['state']),
      support: _str(j['support']),
      reason: _str(j['reason']),
      requires: [for (final r in (j['requires'] as List? ?? const [])) '$r'],
      startChat: StartChatInfo.fromJson(j['start_chat']),
      webview: _bool(j['webview']),
      groups: GroupSupport.fromJson(j['groups']),
      flows: _list(j['flows'], LoginFlow.fromJson),
      logins: _list(j['logins'], (m) => MessengerLogin.fromJson(m, platform: id)),
      error: _str(j['error']),
      finds: _list(j['finds'], FindOffer.fromJson),
    );
  }
}

// ── login steps ──────────────────────────────────────────────────────────────

class LoginOption {
  const LoginOption(this.id, this.name);
  final String id;
  final String name;
}

class LoginField {
  const LoginField({
    required this.id,
    required this.type,
    required this.name,
    this.description = '',
    this.defaultValue = '',
    this.placeholder = '',
    this.optional = false,
    this.pattern = '',
    this.options = const [],
  });
  final String id;

  /// username, phone_number, email, password, 2fa_code, token, url, domain, select.
  final String type;
  final String name;
  final String description;
  final String defaultValue;
  final String placeholder;
  final bool optional;
  final String pattern;
  final List<LoginOption> options;

  bool get secret => type == 'password' || type == 'token';

  factory LoginField.fromJson(Map<String, dynamic> j) => LoginField(
        id: _str(j['id']),
        type: _str(j['type']),
        name: _str(j['name']),
        description: _str(j['description']),
        defaultValue: _str(j['default']),
        placeholder: _str(j['placeholder']),
        optional: _bool(j['optional']),
        pattern: _str(j['pattern']),
        options: _list(j['options'], (o) => LoginOption(_str(o['id']), _str(o['name']))),
      );
}

class LoginDisplay {
  const LoginDisplay({required this.kind, this.data = '', this.imageUrl = ''});

  /// qr, emoji, code or nothing.
  final String kind;
  final String data;
  final String imageUrl;
  factory LoginDisplay.fromJson(Map<String, dynamic> j) =>
      LoginDisplay(kind: _str(j['kind']), data: _str(j['data']), imageUrl: _str(j['image_url']));
}

/// One way a value of a cookie step can be had (a cookie, a header, ...).
class CookieSource {
  const CookieSource({required this.type, required this.name, this.cookieDomain = '', this.requestUrlRegex = ''});
  final String type;
  final String name;
  final String cookieDomain;
  final String requestUrlRegex;
  factory CookieSource.fromJson(Map<String, dynamic> j) => CookieSource(
        type: _str(j['type']),
        name: _str(j['name']),
        cookieDomain: _str(j['cookie_domain']),
        requestUrlRegex: _str(j['request_url_regex']),
      );
}

/// One value the bridge needs from the page, submitted under [id].
class CookieField {
  const CookieField({required this.id, this.required = false, this.sources = const [], this.pattern = ''});
  final String id;
  final bool required;
  final List<CookieSource> sources;
  final String pattern;
  factory CookieField.fromJson(Map<String, dynamic> j) => CookieField(
        id: _str(j['id']),
        required: _bool(j['required']),
        sources: _list(j['sources'], CookieSource.fromJson),
        pattern: _str(j['pattern']),
      );
}

/// A cookie to set in the web view before it loads the page.
class InitialCookie {
  const InitialCookie({required this.name, required this.value, required this.domain, this.path = '/', this.secure = true, this.httpOnly = false});
  final String name;
  final String value;
  final String domain;
  final String path;
  final bool secure;
  final bool httpOnly;
  factory InitialCookie.fromJson(Map<String, dynamic> j) => InitialCookie(
        name: _str(j['name']),
        value: _str(j['value']),
        domain: _str(j['domain']),
        path: j['path'] is String && (j['path'] as String).isNotEmpty ? j['path'] as String : '/',
        secure: j['secure'] == null ? true : _bool(j['secure']),
        httpOnly: _bool(j['http_only']),
      );
}

/// A step that has the person sign in on a web page and hand back what it stored.
class LoginCookies {
  const LoginCookies({
    required this.url,
    this.fields = const [],
    this.userAgent = '',
    this.waitForUrlPattern = '',
    this.extractJs = '',
    this.hidden = false,
    this.jsRequired = false,
    this.initialCookies = const [],
  });
  final String url;
  final List<InitialCookie> initialCookies;
  final String userAgent;
  final String waitForUrlPattern;
  final String extractJs;
  final bool hidden;

  /// The bridge says the page's script must run to get a value: pasting cannot do that.
  final bool jsRequired;
  final List<CookieField> fields;
  factory LoginCookies.fromJson(Map<String, dynamic> j) => LoginCookies(
        url: _str(j['url']),
        userAgent: _str(j['user_agent']),
        waitForUrlPattern: _str(j['wait_for_url_pattern']),
        extractJs: _str(j['extract_js']),
        hidden: _bool(j['hidden']),
        jsRequired: _bool(j['js_required']),
        fields: _list(j['fields'], CookieField.fromJson),
        initialCookies: _list(j['initial_cookies'], InitialCookie.fromJson),
      );
}

/// What the node says about its sign-in browser: where it is, its size, and why it stopped.
class BrowserStatus {
  const BrowserStatus({required this.state, this.host = '', this.reason = '', this.notice = '', this.width = 0, this.height = 0});

  /// starting, waiting, done, failed or closed.
  final String state;
  final String host;
  final String reason;
  final String notice;
  final int width;
  final int height;
  factory BrowserStatus.fromJson(Map<String, dynamic> j) => BrowserStatus(
        state: _str(j['state']),
        host: _str(j['host']),
        reason: _str(j['reason']),
        notice: _str(j['notice']),
        width: j['w'] is num ? (j['w'] as num).toInt() : 0,
        height: j['h'] is num ? (j['h'] as num).toInt() : 0,
      );
}

/// A sign-in browser the node opened: the one-time ticket for its window and what it says.
class BrowserSession {
  const BrowserSession({required this.session, required this.url, required this.status, this.hint = '', this.process = ''});
  final String session;

  /// The window's WebSocket address, ticket included.
  final String url;
  final BrowserStatus status;
  final String hint;

  /// Set for a local-mode handoff: the process to take the values from.
  final String process;
  factory BrowserSession.fromJson(Map<String, dynamic> j, String url) => BrowserSession(
        session: _str(j['session']),
        url: url,
        status: j['status'] is Map ? BrowserStatus.fromJson((j['status'] as Map).cast()) : const BrowserStatus(state: 'starting'),
        hint: _str(j['hint']),
        process: _str(j['process']),
      );
}

/// One step of a login. The bridge drives it: the app only draws what the
/// step asks for and sends back what it asked, so a bridge that changes its
/// login does not need a new client.
class LoginStep {
  const LoginStep({
    required this.processId,
    required this.stepId,
    required this.type,
    this.platform = '',
    this.instructions = '',
    this.canCancel = false,
    this.fields = const [],
    this.display,
    this.cookies,
    this.loginId = '',
  });
  final String processId;
  final String stepId;

  /// user_input, display_and_wait, cookies, client_http, webauthn or complete.
  final String type;
  final String platform;
  final String instructions;
  final bool canCancel;
  final List<LoginField> fields;
  final LoginDisplay? display;
  final LoginCookies? cookies;
  final String loginId;

  bool get done => type == 'complete';

  factory LoginStep.fromJson(Map<String, dynamic> j, {String platform = ''}) => LoginStep(
        processId: _str(j['process_id']),
        stepId: _str(j['step_id']),
        type: _str(j['type']),
        platform: platform,
        instructions: _str(j['instructions']),
        canCancel: _bool(j['can_cancel']),
        fields: _list(j['fields'], LoginField.fromJson),
        display: j['display'] is Map ? LoginDisplay.fromJson((j['display'] as Map).cast()) : null,
        cookies: j['cookies'] is Map ? LoginCookies.fromJson((j['cookies'] as Map).cast()) : null,
        loginId: _str(j['login_id']),
      );
}

// ── chats and messages ───────────────────────────────────────────────────────

/// What a chat accepts, as its bridge reports it.
class BridgedCaps {
  const BridgedCaps({
    this.reply = false,
    this.edit = false,
    this.delete = false,
    this.reaction = false,
    this.thread = false,
    this.files = false,
    this.maxText = 0,
    this.maxFileBytes = 0,
    this.readReceipts = false,
    this.typing = false,
    this.editMaxAgeSeconds = 0,
    this.editMaxCount = 0,
    this.deleteMaxAgeSeconds = 0,
    this.deleteForMe = false,
    this.location = false,
    this.poll = false,
    this.pollEnd = false,
    this.pollHiddenVotes = false,
    this.pollMaxOptions = 0,
    this.pollMultipleOnly = false,
    this.pollOptionMaxLength = 0,
    this.reactionLimit = 0,
    this.allowedReactions = const [],
    this.customEmoji = false,
    this.disappearingMs = const [],
    this.formatting = const [],
    this.image = false,
    this.video = false,
    this.audio = false,
    this.voice = false,
    this.gif = false,
    this.sticker = false,
    this.caption = false,
    this.buttons = false,
    this.replyKeyboard = false,
    this.botCommands = false,
    this.webApp = false,
    this.forward = false,
    this.threadStart = false,
    this.pinMessage = false,
    this.silent = false,
    this.schedule = false,
    this.viewOnce = false,
    this.setDisappear = false,
    this.star = false,
    this.contact = false,
    this.videoNote = false,
    this.locationAs = '',
    this.contactAs = '',
    this.noSend = false,
    this.noSendWhy = '',
  });
  final bool reply, edit, delete, reaction, thread, files, readReceipts, typing;
  final int maxText;
  final int maxFileBytes;

  /// What the room's bridge declares (com.beeper.room_features); nothing declared is off.
  final int editMaxAgeSeconds, editMaxCount, deleteMaxAgeSeconds;
  final bool deleteForMe, location, poll, pollEnd, pollHiddenVotes, pollMultipleOnly, customEmoji;
  final int pollMaxOptions, pollOptionMaxLength;

  /// How many reactions one person may leave on a message (0: not said), and which emoji are allowed (empty: any).
  final int reactionLimit;
  final List<String> allowedReactions;
  final List<int> disappearingMs;
  final List<String> formatting;
  final bool image, video, audio, voice, gif, sticker, caption;

  /// Messenger-specific features: only drawn where the network really has them.
  final bool buttons, replyKeyboard, botCommands, webApp;
  final bool forward, threadStart, pinMessage, silent, schedule, viewOnce, setDisappear, star, contact, videoNote;

  /// How a place and a contact card go where the network has no message for them: `link`, `vcard` or `text`; empty is the network's own.
  final String locationAs, contactAs;

  /// True only where the network said this person may not write here (a channel they only read, an announcement-only
  /// group, a muted member, ...). Unknown rights leave it false, so nobody who can send loses the composer.
  /// [noSendWhy] is the reason code: readonly, announce, banned, left, deleted, system, admins, moderators.
  final bool noSend;
  final String noSendWhy;

  bool formats(String feature) => formatting.contains(feature);

  factory BridgedCaps.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    List<T> list<T>(Object? x, T Function(Object?) f) => x is List ? [for (final e in x) f(e)] : <T>[];
    return BridgedCaps(
      reply: _bool(j['reply']),
      edit: _bool(j['edit']),
      delete: _bool(j['delete']),
      reaction: _bool(j['reaction']),
      thread: _bool(j['thread']),
      files: _bool(j['files']),
      maxText: _int(j['max_text']),
      maxFileBytes: _int(j['max_file_bytes']),
      readReceipts: _bool(j['read_receipts']),
      typing: _bool(j['typing']),
      editMaxAgeSeconds: _int(j['edit_max_age_s']),
      editMaxCount: _int(j['edit_max_count']),
      deleteMaxAgeSeconds: _int(j['delete_max_age_s']),
      deleteForMe: _bool(j['delete_for_me']),
      location: _bool(j['location']),
      poll: _bool(j['poll']),
      pollEnd: _bool(j['poll_end']),
      pollHiddenVotes: _bool(j['poll_hidden_votes']),
      pollMaxOptions: _int(j['poll_max_options']),
      pollMultipleOnly: _bool(j['poll_multiple_choice_only']),
      pollOptionMaxLength: _int(j['poll_option_max_length']),
      reactionLimit: _int(j['reaction_limit']),
      allowedReactions: list(j['allowed_reactions'], _str),
      customEmoji: _bool(j['custom_emoji']),
      disappearingMs: list(j['disappearing_ms'], _int),
      formatting: list(j['formatting'], _str),
      image: _bool(j['image']),
      video: _bool(j['video']),
      audio: _bool(j['audio']),
      voice: _bool(j['voice']),
      gif: _bool(j['gif']),
      sticker: _bool(j['sticker']),
      caption: _bool(j['caption']),
      buttons: _bool(j['buttons']),
      replyKeyboard: _bool(j['reply_keyboard']),
      botCommands: _bool(j['bot_commands']),
      webApp: _bool(j['web_app']),
      forward: _bool(j['forward']),
      threadStart: _bool(j['thread_start']),
      pinMessage: _bool(j['pin_message']),
      silent: _bool(j['silent']),
      schedule: _bool(j['schedule']),
      viewOnce: _bool(j['view_once']),
      setDisappear: _bool(j['set_disappear']),
      star: _bool(j['star']),
      contact: _bool(j['contact']),
      videoNote: _bool(j['video_note']),
      locationAs: _str(j['location_as']),
      contactAs: _str(j['contact_as']),
      noSend: _bool(j['no_send']),
      noSendWhy: _str(j['no_send_why']),
    );
  }
}

class BridgedSender {
  const BridgedSender({required this.id, required this.name, this.avatar = '', this.me = false});
  final String id;
  final String name;
  final String avatar;
  final bool me;
  factory BridgedSender.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return BridgedSender(id: _str(j['id']), name: _str(j['name']), avatar: _str(j['avatar']), me: _bool(j['me']));
  }
}

class BridgedMedia {
  const BridgedMedia({required this.url, this.mime = '', this.name = '', this.size = 0, this.width = 0, this.height = 0, this.durationMs = 0, this.voice = false, this.gif = false});
  final String url;
  final String mime;
  final String name;
  final int size;
  final int width;
  final int height;
  final int durationMs;
  final bool voice;

  /// A looping clip that plays by itself and silently (a GIF sent as mp4/webm).
  final bool gif;
  factory BridgedMedia.fromJson(Map<String, dynamic> j) => BridgedMedia(
        url: _str(j['url']),
        mime: _str(j['mime']),
        name: _str(j['name']),
        size: _int(j['size']),
        width: _int(j['width']),
        height: _int(j['height']),
        durationMs: _int(j['duration_ms']),
        voice: _bool(j['voice']),
        gif: _bool(j['gif']),
      );
}

/// What a chat has shared, as the node sorts it: media, gif, audio, voice, files, docs, links.
class LibraryItem {
  const LibraryItem({required this.kind, required this.messageId, required this.ts, required this.sender, this.media, this.url = '', this.text = ''});
  final String kind;
  final String messageId;
  final int ts;
  final BridgedSender sender;
  final BridgedMedia? media;
  final String url;
  final String text;
  factory LibraryItem.fromJson(Map<String, dynamic> j) => LibraryItem(
        kind: _str(j['kind']),
        messageId: _str(j['message_id']),
        ts: _int(j['ts']),
        sender: BridgedSender.fromJson(j['sender']),
        media: j['media'] is Map ? BridgedMedia.fromJson((j['media'] as Map).cast()) : null,
        url: _str(j['url']),
        text: _str(j['text']),
      );
}

class LibraryPage {
  const LibraryPage({this.items = const [], this.next = '', this.counts = const {}});
  final List<LibraryItem> items;
  final String next;
  final Map<String, int> counts;
}

class BridgedReaction {
  const BridgedReaction({required this.key, required this.count, this.mine = false, this.by = const []});
  final String key;
  final int count;
  final bool mine;

  /// Who reacted, by name (at most 20).
  final List<String> by;
}

class PollAnswer {
  const PollAnswer({required this.id, required this.text, this.votes = 0, this.mine = false});
  final String id;
  final String text;
  final int votes;
  final bool mine;
}

/// A poll message, its votes counted by the gateway.
/// A person's card inside a message.
class BridgedContact {
  const BridgedContact({required this.name, this.phone = ''});
  final String name, phone;
}

class BridgedPoll {
  const BridgedPoll({required this.question, required this.answers, this.maxSelections = 1, this.disclosed = true, this.ended = false, this.voters = 0});
  final String question;
  final List<PollAnswer> answers;
  final int maxSelections;
  final bool disclosed;
  final bool ended;
  final int voters;

  factory BridgedPoll.fromJson(Map<String, dynamic> j) => BridgedPoll(
        question: _str(j['question']),
        answers: _list(j['answers'], (a) => PollAnswer(id: _str(a['id']), text: _str(a['text']), votes: _int(a['votes']), mine: _bool(a['mine']))),
        maxSelections: _int(j['max_selections']) <= 0 ? 1 : _int(j['max_selections']),
        disclosed: j['disclosed'] != false,
        ended: _bool(j['ended']),
        voters: _int(j['voters']),
      );

  Map<String, dynamic> toJson() => {
        'question': question,
        'max_selections': maxSelections,
        'disclosed': disclosed,
        'ended': ended,
        'voters': voters,
        'answers': [for (final a in answers) {'id': a.id, 'text': a.text, 'votes': a.votes, 'mine': a.mine}],
      };
}

/// One tappable thing under a message, or one key of a bot's keyboard.
class BridgedButton {
  const BridgedButton({required this.id, required this.text, required this.kind, this.url = '', this.style = ''});
  final String id;
  final String text;

  /// callback, url, copy, webapp, switch_inline, profile, text, request_phone, request_geo, request_poll, buy, game or disabled.
  final String kind;

  /// url: the link; copy: the text to copy; switch_inline: the query; webapp: the address the network gave (a press asks for a signed one).
  final String url;

  /// primary, danger, success or empty.
  final String style;

  /// What the app can do with this kind today; the rest is drawn dimmed.
  bool get actionable => const {'callback', 'url', 'copy', 'webapp', 'text'}.contains(kind);

  factory BridgedButton.fromJson(Map<String, dynamic> j) =>
      BridgedButton(id: _str(j['id']), text: _str(j['text']), kind: _str(j['kind']).isEmpty ? 'disabled' : _str(j['kind']), url: _str(j['url']), style: _str(j['style']));
}

List<List<BridgedButton>> _buttonRows(Object? v) {
  if (v is! List) return const [];
  final rows = <List<BridgedButton>>[];
  for (final r in v) {
    if (r is! List) continue;
    final row = [for (final b in r) if (b is Map) BridgedButton.fromJson(b.cast<String, dynamic>())];
    if (row.isNotEmpty) rows.add(row);
  }
  return rows;
}

/// The keys a bot shows under the composer.
class BridgedKeyboard {
  const BridgedKeyboard({this.rows = const [], this.oneTime = false, this.resize = false, this.persistent = false, this.placeholder = '', this.hide = false});
  final List<List<BridgedButton>> rows;
  final bool oneTime, resize, persistent, hide;
  final String placeholder;

  factory BridgedKeyboard.fromJson(Map<String, dynamic> j) => BridgedKeyboard(
        rows: _buttonRows(j['rows']),
        oneTime: _bool(j['one_time']),
        resize: _bool(j['resize']),
        persistent: _bool(j['persistent']),
        placeholder: _str(j['placeholder']),
        hide: _bool(j['hide']),
      );
}

class BotCommand {
  const BotCommand({required this.command, this.description = ''});
  final String command;
  final String description;
}

/// What a chat with a bot offers.
class BotInfo {
  const BotInfo({this.description = '', this.commands = const [], this.menuText = '', this.menuUrl = '', this.inline = false});
  final String description;
  final List<BotCommand> commands;

  /// The bot's menu button: a mini app the chat opens (empty when it only lists commands).
  final String menuText, menuUrl;
  final bool inline;

  bool get isEmpty => commands.isEmpty && menuUrl.isEmpty;

  factory BotInfo.fromJson(Map<String, dynamic> j) => BotInfo(
        description: _str(j['description']),
        commands: _list(j['commands'], (c) => BotCommand(command: _str(c['command']), description: _str(c['description']))),
        menuText: _str(j['menu_text']),
        menuUrl: _str(j['menu_url']),
        inline: _bool(j['inline']),
      );
}

/// What the network answered to a button press.
class ButtonResult {
  const ButtonResult({this.text = '', this.alert = false, this.url = '', this.webApp = false, this.full = false});
  final String text;
  final bool alert;
  final String url;
  final bool webApp;
  final bool full;

  factory ButtonResult.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return ButtonResult(text: _str(j['text']), alert: _bool(j['alert']), url: _str(j['url']), webApp: _bool(j['web_app']), full: _bool(j['full']));
  }
}

class BridgedMessage {
  const BridgedMessage({
    required this.id,
    required this.chatId,
    required this.sender,
    required this.kind,
    required this.body,
    required this.ts,
    this.media,
    this.replyTo = '',
    this.thread = '',
    this.edited = false,
    this.redacted = false,
    this.reactions = const [],
    this.location = '',
    this.contact,
    this.html = '',
    this.poll,
    this.buttons = const [],
    this.keyboard,
    this.forwarded = false,
    this.viewOnce = false,
    this.pinned = false,
    this.starred = false,
    this.expiresAt = 0,
    this.native = const {},
    this.plugin,
  });
  final String id;
  final String chatId;
  final BridgedSender sender;

  /// text, notice, emote, image, video, audio, file, sticker or location.
  final String kind;
  final String body;
  final int ts;
  final BridgedMedia? media;
  final String replyTo;
  final String thread;
  final bool edited;
  final bool redacted;
  final List<BridgedReaction> reactions;
  final String location;

  /// The card of a shared contact (kind `contact`); null for any other message.
  final BridgedContact? contact;

  /// The formatted body (HTML). Parse it against a short allow-list; never render it as HTML.
  final String html;
  final BridgedPoll? poll;

  /// Rows of buttons under the message (an inline keyboard) and the bot keyboard it sets.
  final List<List<BridgedButton>> buttons;
  final BridgedKeyboard? keyboard;

  /// Flags the network set: forwarded from elsewhere, opens once, pinned or starred, and when it disappears (ms; 0 stays).
  final bool forwarded, viewOnce, pinned, starred;
  final int expiresAt;

  /// What the network's bridge added (fi.mau.*, com.beeper.*, org.matrix.msc*): the data a plugin draws from.
  final Map<String, dynamic> native;

  /// What the node's plugins drew for this message (`{above, body, below, media}`), as it came: the node runs the
  /// plugins and sends their result with the message. Read it with `PluginSlots.parse`; null when nothing was drawn.
  final Map<String, dynamic>? plugin;

  DateTime get at => DateTime.fromMillisecondsSinceEpoch(ts);

  /// A copy with a few fields changed: what the app shows at once for an action the network has not confirmed yet.
  BridgedMessage copyWith({String? body, String? html, bool? edited, bool? redacted, List<BridgedReaction>? reactions, BridgedPoll? poll, bool? pinned, bool? starred}) => BridgedMessage(
        id: id,
        chatId: chatId,
        sender: sender,
        kind: kind,
        body: body ?? this.body,
        ts: ts,
        media: media,
        replyTo: replyTo,
        thread: thread,
        edited: edited ?? this.edited,
        redacted: redacted ?? this.redacted,
        reactions: reactions ?? this.reactions,
        location: location,
        contact: contact,
        html: html ?? this.html,
        poll: poll ?? this.poll,
        buttons: buttons,
        keyboard: keyboard,
        forwarded: forwarded,
        viewOnce: viewOnce,
        pinned: pinned ?? this.pinned,
        starred: starred ?? this.starred,
        expiresAt: expiresAt,
        native: native,
        plugin: plugin,
      );

  factory BridgedMessage.fromJson(Map<String, dynamic> j) => BridgedMessage(
        id: _str(j['id']),
        chatId: _str(j['chat_id']),
        sender: BridgedSender.fromJson(j['sender']),
        kind: _str(j['kind']).isEmpty ? 'text' : _str(j['kind']),
        body: _str(j['body']),
        ts: _int(j['ts']),
        media: j['media'] is Map ? BridgedMedia.fromJson((j['media'] as Map).cast()) : null,
        replyTo: _str(j['reply_to']),
        thread: _str(j['thread']),
        edited: _bool(j['edited']),
        redacted: _bool(j['redacted']),
        reactions: _list(j['reactions'], (r) => BridgedReaction(key: _str(r['key']), count: _int(r['count']), mine: _bool(r['mine']), by: [for (final n in (r['by'] as List? ?? const [])) '$n'])),
        location: _str(j['location']),
        contact: j['contact'] is Map ? BridgedContact(name: _str((j['contact'] as Map)['name']), phone: _str((j['contact'] as Map)['phone'])) : null,
        html: _str(j['html']),
        poll: j['poll'] is Map ? BridgedPoll.fromJson((j['poll'] as Map).cast()) : null,
        buttons: _buttonRows(j['buttons']),
        keyboard: j['keyboard'] is Map ? BridgedKeyboard.fromJson((j['keyboard'] as Map).cast()) : null,
        forwarded: _bool(j['forwarded']),
        viewOnce: _bool(j['view_once']),
        pinned: _bool(j['pinned']),
        starred: _bool(j['starred']),
        expiresAt: _int(j['expires_at']),
        native: j['native'] is Map ? (j['native'] as Map).cast<String, dynamic>() : const {},
        plugin: j['plugin'] is Map && (j['plugin'] as Map).isNotEmpty ? (j['plugin'] as Map).cast<String, dynamic>() : null,
      );
}

class BridgedChat {
  const BridgedChat({
    required this.id,
    required this.platform,
    required this.title,
    required this.kind,
    this.loginId = '',
    this.avatar = '',
    this.workspace = '',
    this.members = 0,
    this.unread = 0,
    this.last,
    this.activityAt = 0,
    this.request = false,
    this.blocked = false,
    this.caps = const BridgedCaps(),
    this.agentAccess = false,
    this.pinned = false,
    this.muted = false,
    this.bot,
    this.disappearAfter = 0,
    this.clearMode = '',
  });
  final String id;
  final String platform;
  final String loginId;
  final String title;

  /// What clearing this chat does on its network, as the node says: `empties` (the chat stays, empty), `removes` (the network
  /// deletes the conversation for the person: it leaves the list) or empty (only the app's own view is emptied).
  final String clearMode;

  /// dm, group or channel.
  final String kind;
  final String avatar;
  final String workspace;
  final int members;
  final int unread;
  final BridgedMessage? last;
  final int activityAt;
  final bool request;
  final bool blocked;
  final BridgedCaps caps;

  /// Whether the person let their agents read this chat. Off until they do.
  final bool agentAccess;

  /// The person's own choices about the chat, kept by the node (they never reach the network).
  final bool pinned;
  final bool muted;

  /// Set for a chat with a bot: its commands and menu app.
  final BotInfo? bot;

  /// The chat's disappearing-message timer in seconds (0: off).
  final int disappearAfter;

  /// A copy with a few fields changed (the chat list shows an action at once, before the node answers).
  BridgedChat copyWith({int? unread, BridgedMessage? last, int? activityAt, bool? pinned, bool? muted, int? disappearAfter}) => BridgedChat(
        id: id,
        platform: platform,
        loginId: loginId,
        title: title,
        kind: kind,
        avatar: avatar,
        workspace: workspace,
        members: members,
        unread: unread ?? this.unread,
        last: last ?? this.last,
        activityAt: activityAt ?? this.activityAt,
        request: request,
        blocked: blocked,
        caps: caps,
        agentAccess: agentAccess,
        pinned: pinned ?? this.pinned,
        muted: muted ?? this.muted,
        bot: bot,
        disappearAfter: disappearAfter ?? this.disappearAfter,
        clearMode: clearMode,
      );

  /// The prefix of an [avatar] that is a Decillion file (the node stores a chat's picture as one): `file/<id>`.
  static const avatarFilePrefix = 'file/';

  factory BridgedChat.fromJson(Map<String, dynamic> j) => BridgedChat(
        id: _str(j['id']),
        platform: _str(j['platform']),
        loginId: _str(j['login_id']),
        title: _str(j['title']).isEmpty ? appL10n.chat : _str(j['title']),
        kind: _str(j['kind']),
        // The node keeps a chat's picture as a Decillion file once it has stored it: that wins over the bridge's token.
        avatar: _str(j['avatar_file']).isNotEmpty ? '${BridgedChat.avatarFilePrefix}${_str(j['avatar_file'])}' : _str(j['avatar']),
        workspace: _str(j['workspace']),
        members: _int(j['members']),
        unread: _int(j['unread']),
        last: j['last'] is Map ? BridgedMessage.fromJson((j['last'] as Map).cast()) : null,
        activityAt: _int(j['activity_at']),
        request: _bool(j['request']),
        blocked: _bool(j['blocked']),
        caps: BridgedCaps.fromJson(j['caps']),
        agentAccess: _bool(j['agent_access']),
        pinned: _bool(j['pinned']),
        muted: _bool(j['muted']),
        bot: j['bot'] is Map ? BotInfo.fromJson((j['bot'] as Map).cast()) : null,
        disappearAfter: _int(j['disappear_after_s']),
        clearMode: _str(j['clear_mode']),
      );
}

/// What a clear did: the chat as it is now, whether the network did it (`network`) or only the app's view hides the messages
/// (`device`), and whether the chat left the list.
class ChatClearResult {
  const ChatClearResult({required this.chat, this.scope = 'device', this.removed = false});
  final BridgedChat chat;
  final String scope;
  final bool removed;
  bool get onNetwork => scope == 'network';
}

/// Messages oldest first. Networks time to the second, so several messages often share a time: those keep the order they were
/// given in (the node's own order, which is how they were written), except that when both ids are plain numbers (Telegram's
/// are, and grow) the numbers say. Never by comparing ids as text: a network's ids are random, and "9" sorts after "10".
List<BridgedMessage> orderMessages(Iterable<BridgedMessage> messages) {
  final list = [for (final m in messages) m];
  final order = [for (var i = 0; i < list.length; i++) i]
    ..sort((i, j) {
      final a = list[i], b = list[j];
      if (a.ts != b.ts) return a.ts.compareTo(b.ts);
      final x = int.tryParse(a.id), y = int.tryParse(b.id);
      if (x != null && y != null && x != y) return x.compareTo(y);
      return i.compareTo(j);
    });
  return [for (final i in order) list[i]];
}

/// One change the node reports.
class GatewayEvent {
  const GatewayEvent(this.type,
      {this.chatId = '', this.chat, this.message, this.typing = const [], this.snapshot, this.platform = '', this.state = '', this.count = 0});
  final String type;

  /// A `sync` event: which network's chat list it is about, whether it is `syncing` or `idle`,
  /// and how many chats the network has.
  final String platform;
  final String state;
  final int count;
  final String chatId;
  final BridgedChat? chat;
  final BridgedMessage? message;
  final List<String> typing;

  /// The opening `snapshot` event: every chat as it is now.
  final List<BridgedChat>? snapshot;

  factory GatewayEvent.parse(String type, Map<String, dynamic> j) {
    if (type == 'snapshot') {
      return GatewayEvent(type, snapshot: _list(j['chats'], BridgedChat.fromJson));
    }
    return GatewayEvent(
      _str(j['type']).isEmpty ? type : _str(j['type']),
      chatId: _str(j['chat_id']),
      chat: j['chat'] is Map ? BridgedChat.fromJson((j['chat'] as Map).cast()) : null,
      message: j['message'] is Map ? BridgedMessage.fromJson((j['message'] as Map).cast()) : null,
      typing: [for (final t in (j['typing'] as List? ?? const [])) '$t'],
      platform: _str(j['platform']),
      state: _str(j['state']),
      count: j['count'] is num ? (j['count'] as num).toInt() : 0,
    );
  }
}

/// Where a network's chat list stands: how many chats the person has there and whether more are
/// still arriving (a bridge makes one room per chat after a login, over seconds or minutes).
class PlatformSync {
  const PlatformSync({required this.platform, this.chats = 0, this.syncing = false, this.joined = 0});
  final String platform;
  final int chats;
  final bool syncing;

  /// Rooms the gateway joined on this call that the live stream had missed.
  final int joined;

  factory PlatformSync.fromJson(Map<String, dynamic> j) => PlatformSync(
        platform: _str(j['platform']),
        chats: j['chats'] is num ? (j['chats'] as num).toInt() : 0,
        syncing: j['syncing'] == true,
        joined: j['joined'] is num ? (j['joined'] as num).toInt() : 0,
      );
}


/// A messenger plugin the node runs: what it is and which networks it draws. (Its code runs on the node; [hash] is its identity there.)
class PluginInfo {
  const PluginInfo({
    required this.id,
    required this.name,
    required this.version,
    required this.hash,
    this.networks = const [],
    this.hooks = const [],
    this.capabilities = const [],
    this.size = 0,
  });
  final String id;
  final String name;
  final String version;
  final String hash;
  final List<String> networks;
  final List<String> hooks;
  final List<String> capabilities;
  final int size;

  /// Whether it draws messages of [network] ("*" is every network).
  bool drawsFor(String network) => networks.contains('*') || networks.contains(network);

  factory PluginInfo.fromJson(Map<String, dynamic> j) => PluginInfo(
        id: _str(j['id']),
        name: _str(j['name']),
        version: _str(j['version']),
        hash: _str(j['hash']),
        networks: [for (final n in (j['networks'] as List? ?? const [])) '$n'],
        hooks: [for (final n in (j['hooks'] as List? ?? const [])) '$n'],
        capabilities: [for (final n in (j['capabilities'] as List? ?? const [])) '$n'],
        size: _int(j['size']),
      );
}


// ── groups ───────────────────────────────────────────────────────────────────

/// Which changes to a group a network's bridge takes from this app.
class GroupSupport {
  const GroupSupport({this.rename = false, this.topic = false, this.avatar = false, this.invite = false, this.kick = false, this.leave = false, this.roles = false});
  final bool rename, topic, avatar, invite, kick, leave, roles;

  bool get any => rename || topic || avatar || invite || kick || leave || roles;

  factory GroupSupport.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return GroupSupport(
      rename: _bool(j['rename']),
      topic: _bool(j['topic']),
      avatar: _bool(j['avatar']),
      invite: _bool(j['invite']),
      kick: _bool(j['kick']),
      leave: _bool(j['leave']),
      roles: _bool(j['roles']),
    );
  }
}

/// How a bridge limits one field of a new group.
class GroupFieldRule {
  const GroupFieldRule({this.allowed = false, this.required = false, this.minLength = 0, this.maxLength = 0, this.timers = const []});
  final bool allowed;
  final bool required;
  final int minLength;
  final int maxLength;

  /// For disappearing messages: the timers the network allows, in milliseconds.
  final List<int> timers;

  factory GroupFieldRule.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    final settings = j['settings'] is Map ? (j['settings'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return GroupFieldRule(
      allowed: _bool(j['allowed']),
      required: _bool(j['required']),
      minLength: _int(j['min_length']),
      maxLength: _int(j['max_length']),
      timers: [for (final t in (settings['timers'] as List? ?? const [])) _int(t)],
    );
  }
}

/// One kind of group a network can create ("group", "public-channel"...), with the bridge's limits.
class GroupType {
  const GroupType({
    required this.id,
    this.description = '',
    this.name = const GroupFieldRule(),
    this.username = const GroupFieldRule(),
    this.avatar = const GroupFieldRule(),
    this.topic = const GroupFieldRule(),
    this.disappear = const GroupFieldRule(),
    this.participants = const GroupFieldRule(),
  });
  final String id;
  final String description;
  final GroupFieldRule name, username, avatar, topic, disappear, participants;

  factory GroupType.fromJson(Map<String, dynamic> j) => GroupType(
        id: _str(j['id']),
        description: _str(j['description']),
        name: GroupFieldRule.fromJson(j['name']),
        username: GroupFieldRule.fromJson(j['username']),
        avatar: GroupFieldRule.fromJson(j['avatar']),
        topic: GroupFieldRule.fromJson(j['topic']),
        disappear: GroupFieldRule.fromJson(j['disappear']),
        participants: GroupFieldRule.fromJson(j['participants']),
      );
}

/// What groups a network can create, and what it lets be changed afterwards.
class GroupTypes {
  const GroupTypes({this.types = const [], this.manage = const GroupSupport()});
  final List<GroupType> types;
  final GroupSupport manage;
  bool get canCreate => types.isNotEmpty;

  factory GroupTypes.fromJson(Map<String, dynamic> j) =>
      GroupTypes(types: _list(j['types'], GroupType.fromJson), manage: GroupSupport.fromJson(j['manage']));
}

/// A person of a network: someone to add to a group.
class PersonRef {
  const PersonRef({required this.id, this.name = '', this.avatar = '', this.mxid = '', this.identifiers = const []});
  final String id;
  final String name;
  final String avatar;

  /// The person's Matrix user (what the gateway invites to an existing group).
  final String mxid;
  final List<String> identifiers;

  String get label => name.isNotEmpty ? name : (identifiers.isNotEmpty ? identifiers.first : id);

  factory PersonRef.fromJson(Map<String, dynamic> j) => PersonRef(
        id: _str(j['id']),
        name: _str(j['name']),
        avatar: _str(j['avatar']),
        mxid: _str(j['mxid']),
        identifiers: [for (final i in (j['identifiers'] as List? ?? const [])) '$i'],
      );
}

/// One member of a group.
class GroupMember {
  const GroupMember({required this.id, required this.name, this.avatar = '', this.me = false, this.admin = false, this.pending = false, this.canRemove = false, this.canSetRole = false});
  final String id;
  final String name;
  final String avatar;
  final bool me;
  final bool admin;

  /// Invited, not joined yet.
  final bool pending;
  final bool canRemove;
  final bool canSetRole;

  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
        id: _str(j['id']),
        name: _str(j['name']),
        avatar: _str(j['avatar']),
        me: _bool(j['me']),
        admin: _str(j['role']) == 'admin',
        pending: _bool(j['pending']),
        canRemove: _bool(j['can_remove']),
        canSetRole: _bool(j['can_set_role']),
      );
}

/// What the person may do to a group right now: their power in the room, narrowed by what the
/// network's bridge takes.
class GroupCan {
  const GroupCan({this.rename = false, this.topic = false, this.avatar = false, this.invite = false, this.kick = false, this.roles = false, this.leave = false});
  final bool rename, topic, avatar, invite, kick, roles, leave;

  bool get edit => rename || topic || avatar;

  factory GroupCan.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return GroupCan(
      rename: _bool(j['rename']),
      topic: _bool(j['topic']),
      avatar: _bool(j['avatar']),
      invite: _bool(j['invite']),
      kick: _bool(j['kick']),
      roles: _bool(j['roles']),
      leave: _bool(j['leave']),
    );
  }
}

/// Whether someone is around, as the network says it. Nothing is guessed: all empty means the network did not say.
class BridgedPresence {
  const BridgedPresence({this.online = false, this.lastSeen, this.approx = ''});
  final bool online;
  final DateTime? lastSeen;

  /// A coarse answer when the exact time is hidden: recently, last_week or last_month.
  final String approx;
  bool get known => online || lastSeen != null || approx.isNotEmpty;
  factory BridgedPresence.fromJson(Map<String, dynamic> j) {
    final ms = _int(j['last_seen']);
    return BridgedPresence(online: _bool(j['online']), lastSeen: ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null, approx: _str(j['approx']));
  }
}

class ProfileLink {
  const ProfileLink({required this.label, required this.url});
  final String label;
  final String url;
}

/// One more labelled line a network gives (a title, pronouns, a role). [key] is stable ("title", "pronouns", ...).
class ProfileField {
  const ProfileField({required this.key, required this.label, required this.value});
  final String key;
  final String label;
  final String value;
}

/// The profile of a person, a group or a channel, in one shape for every network (the node's `messenger.profile`).
/// A field the network has no word for is empty; [rich] false means only what the chat list knew.
class BridgedProfile {
  const BridgedProfile({
    required this.chatId,
    this.platform = '',
    this.kind = 'dm',
    this.userId = '',
    this.name = '',
    this.username = '',
    this.about = '',
    this.avatar = '',
    this.phone = '',
    this.email = '',
    this.birthday = '',
    this.verified = false,
    this.bot = false,
    this.warning = '',
    this.contact = false,
    this.blocked = false,
    this.canMessage = false,
    this.messageTo = '',
    this.presence,
    this.members = 0,
    this.online = 0,
    this.admins = 0,
    this.banned = 0,
    this.commonChats = 0,
    this.created,
    this.isPublic = false,
    this.inviteLink = '',
    this.slowmodeSeconds = 0,
    this.disappearingSeconds = 0,
    this.linkedChat = '',
    this.links = const [],
    this.fields = const [],
    this.rich = false,
  });
  final String chatId;
  final String platform;

  /// dm (a person), group or channel.
  final String kind;

  /// Set when this is a participant seen in a chat, not the chat itself.
  final String userId;
  final String name;
  final String username;
  final String about;
  final String avatar;
  final String phone;
  final String email;
  final String birthday;
  final bool verified;
  final bool bot;

  /// The network's own flag on the account: scam, fake, restricted, deleted, deactivated, archived.
  final String warning;
  final bool contact;
  final bool blocked;

  /// What opens a direct chat with this person, as `messenger.chat_start` takes it; empty from a node that does not say.
  final String messageTo;

  /// The network opens a direct chat with this person from here.
  final bool canMessage;
  final BridgedPresence? presence;
  final int members;
  final int online;
  final int admins;
  final int banned;
  final int commonChats;
  final DateTime? created;
  final bool isPublic;
  final String inviteLink;
  final int slowmodeSeconds;
  final int disappearingSeconds;
  final String linkedChat;
  final List<ProfileLink> links;
  final List<ProfileField> fields;
  final bool rich;

  bool get isPerson => kind == 'dm';
  bool get isChannel => kind == 'channel';
  bool get isGroup => kind == 'group';

  factory BridgedProfile.fromJson(Map<String, dynamic> j) {
    final p = j['profile'] is Map ? (j['profile'] as Map).cast<String, dynamic>() : j;
    final created = _int(p['created']);
    return BridgedProfile(
      chatId: _str(p['chat_id']),
      platform: _str(p['platform']),
      kind: _str(p['kind']).isEmpty ? 'dm' : _str(p['kind']),
      userId: _str(p['user_id']),
      name: _str(p['name']),
      username: _str(p['username']),
      about: _str(p['about']),
      avatar: _str(p['avatar']),
      phone: _str(p['phone']),
      email: _str(p['email']),
      birthday: _str(p['birthday']),
      verified: _bool(p['verified']),
      bot: _bool(p['bot']),
      warning: _str(p['warning']),
      contact: _bool(p['contact']),
      blocked: _bool(p['blocked']),
      canMessage: _bool(p['can_message']),
      messageTo: _str(p['message_to']),
      presence: p['presence'] is Map ? BridgedPresence.fromJson((p['presence'] as Map).cast<String, dynamic>()) : null,
      members: _int(p['members']),
      online: _int(p['online']),
      admins: _int(p['admins']),
      banned: _int(p['banned']),
      commonChats: _int(p['common_chats']),
      created: created > 0 ? DateTime.fromMillisecondsSinceEpoch(created) : null,
      isPublic: _bool(p['public']),
      inviteLink: _str(p['invite_link']),
      slowmodeSeconds: _int(p['slowmode_s']),
      disappearingSeconds: _int(p['disappearing_s']),
      linkedChat: _str(p['linked_chat']),
      links: _list(p['links'], (m) => ProfileLink(label: _str(m['label']), url: _str(m['url']))),
      fields: _list(p['fields'], (m) => ProfileField(key: _str(m['key']), label: _str(m['label']), value: _str(m['value']))),
      rich: _bool(p['rich']),
    );
  }
}

/// A group's page: details, members and what the person may do.
class GroupDetails {
  const GroupDetails({required this.chatId, required this.name, this.topic = '', this.avatar = '', this.members = const [], this.partial = false, this.can = const GroupCan()});
  final String chatId;
  final String name;
  final String topic;
  final String avatar;
  final List<GroupMember> members;

  /// The network gave only some of the members: the rest are found by searching.
  final bool partial;
  final GroupCan can;

  factory GroupDetails.fromJson(Map<String, dynamic> j) {
    final g = j['group'] is Map ? (j['group'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return GroupDetails(
      chatId: _str(g['chat_id']),
      name: _str(g['name']),
      topic: _str(g['topic']),
      avatar: _str(g['avatar']),
      members: _list(g['members'], GroupMember.fromJson),
      partial: _bool(g['partial']),
      can: GroupCan.fromJson(j['can']),
    );
  }
}

/// What became of a change after the network's bridge handled it. [pending]: it was sent and
/// the network had not said yet.
class GroupOutcome {
  const GroupOutcome({this.ok = false, this.pending = false, this.unconfirmed = false});
  final bool ok;
  final bool pending;

  /// Done on this server; the network's own answer cannot be seen (leaving a group).
  final bool unconfirmed;
  factory GroupOutcome.fromJson(Map<String, dynamic> j) => GroupOutcome(ok: _bool(j['ok']), pending: _bool(j['pending']), unconfirmed: _bool(j['unconfirmed']));
}

/// A group that was created. [failed] says who the network would not add, with why.
class NewGroup {
  const NewGroup({required this.chatId, this.pending = false, this.failed = const {}});
  final String chatId;
  final bool pending;
  final Map<String, String> failed;

  factory NewGroup.fromJson(Map<String, dynamic> j) {
    final f = j['failed'] is Map ? (j['failed'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return NewGroup(
      chatId: _str(j['chat_id']),
      pending: _bool(j['pending']),
      failed: {for (final e in f.entries) e.key: e.value is Map ? _str((e.value as Map)['reason']) : _str(e.value)},
    );
  }
}
