import 'messenger_json.dart';
import 'receipt.dart';

class BridgedSender {
  const BridgedSender({required this.id, required this.name, this.avatar = '', this.me = false});
  final String id;
  final String name;
  final String avatar;
  final bool me;
  factory BridgedSender.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return BridgedSender(
      id: messengerStr(j['id']),
      name: messengerStr(j['name']),
      avatar: messengerStr(j['avatar']),
      me: messengerBool(j['me']),
    );
  }
}

class BridgedMedia {
  const BridgedMedia({
    required this.url,
    this.thumb = '',
    this.mime = '',
    this.name = '',
    this.size = 0,
    this.width = 0,
    this.height = 0,
    this.durationMs = 0,
    this.voice = false,
    this.gif = false,
  });
  final String url;

  /// A smaller picture of it, or a video's still; empty when the network has none.
  final String thumb;
  final String mime;
  final String name;
  final int size;
  final int width;
  final int height;
  final int durationMs;
  final bool voice;

  /// A looping clip that plays by itself and silently (a GIF sent as mp4/webm).
  final bool gif;

  bool get isVideo => mime.startsWith('video/');

  /// The picture to show of it before it is opened: empty for a video without a still.
  String get still => thumb.isNotEmpty ? thumb : (isVideo ? '' : url);

  /// Width over height; 0 when it was not told.
  double get shape => width > 0 && height > 0 ? width / height : 0;

  factory BridgedMedia.fromJson(Map<String, dynamic> j) => BridgedMedia(
    url: messengerStr(j['url']),
    thumb: messengerStr(j['thumb']),
    mime: messengerStr(j['mime']),
    name: messengerStr(j['name']),
    size: messengerInt(j['size']),
    width: messengerInt(j['width']),
    height: messengerInt(j['height']),
    durationMs: messengerInt(j['duration_ms']),
    voice: messengerBool(j['voice']),
    gif: messengerBool(j['gif']),
  );
}

/// What a chat has shared, as the node sorts it: media, gif, audio, voice, files, docs, links.
class LibraryItem {
  const LibraryItem({
    required this.kind,
    required this.messageId,
    required this.ts,
    required this.sender,
    this.media,
    this.url = '',
    this.text = '',
  });
  final String kind;
  final String messageId;
  final int ts;
  final BridgedSender sender;
  final BridgedMedia? media;
  final String url;
  final String text;
  factory LibraryItem.fromJson(Map<String, dynamic> j) => LibraryItem(
    kind: messengerStr(j['kind']),
    messageId: messengerStr(j['message_id']),
    ts: messengerInt(j['ts']),
    sender: BridgedSender.fromJson(j['sender']),
    media: j['media'] is Map ? BridgedMedia.fromJson((j['media'] as Map).cast()) : null,
    url: messengerStr(j['url']),
    text: messengerStr(j['text']),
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
  const BridgedPoll({
    required this.question,
    required this.answers,
    this.maxSelections = 1,
    this.disclosed = true,
    this.ended = false,
    this.voters = 0,
  });
  final String question;
  final List<PollAnswer> answers;
  final int maxSelections;
  final bool disclosed;
  final bool ended;
  final int voters;

  factory BridgedPoll.fromJson(Map<String, dynamic> j) => BridgedPoll(
    question: messengerStr(j['question']),
    answers: messengerList(
      j['answers'],
      (a) => PollAnswer(
        id: messengerStr(a['id']),
        text: messengerStr(a['text']),
        votes: messengerInt(a['votes']),
        mine: messengerBool(a['mine']),
      ),
    ),
    maxSelections: messengerInt(j['max_selections']) <= 0 ? 1 : messengerInt(j['max_selections']),
    disclosed: j['disclosed'] != false,
    ended: messengerBool(j['ended']),
    voters: messengerInt(j['voters']),
  );

  Map<String, dynamic> toJson() => {
    'question': question,
    'max_selections': maxSelections,
    'disclosed': disclosed,
    'ended': ended,
    'voters': voters,
    'answers': [
      for (final a in answers) {'id': a.id, 'text': a.text, 'votes': a.votes, 'mine': a.mine},
    ],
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

  factory BridgedButton.fromJson(Map<String, dynamic> j) => BridgedButton(
    id: messengerStr(j['id']),
    text: messengerStr(j['text']),
    kind: messengerStr(j['kind']).isEmpty ? 'disabled' : messengerStr(j['kind']),
    url: messengerStr(j['url']),
    style: messengerStr(j['style']),
  );
}

List<List<BridgedButton>> _buttonRows(Object? v) {
  if (v is! List) return const [];
  final rows = <List<BridgedButton>>[];
  for (final r in v) {
    if (r is! List) continue;
    final row = [
      for (final b in r)
        if (b is Map) BridgedButton.fromJson(b.cast<String, dynamic>()),
    ];
    if (row.isNotEmpty) rows.add(row);
  }
  return rows;
}

/// The keys a bot shows under the composer.
class BridgedKeyboard {
  const BridgedKeyboard({
    this.rows = const [],
    this.oneTime = false,
    this.resize = false,
    this.persistent = false,
    this.placeholder = '',
    this.hide = false,
  });
  final List<List<BridgedButton>> rows;
  final bool oneTime, resize, persistent, hide;
  final String placeholder;

  factory BridgedKeyboard.fromJson(Map<String, dynamic> j) => BridgedKeyboard(
    rows: _buttonRows(j['rows']),
    oneTime: messengerBool(j['one_time']),
    resize: messengerBool(j['resize']),
    persistent: messengerBool(j['persistent']),
    placeholder: messengerStr(j['placeholder']),
    hide: messengerBool(j['hide']),
  );
}

class BotCommand {
  const BotCommand({required this.command, this.description = ''});
  final String command;
  final String description;
}

/// What a chat with a bot offers.
class BotInfo {
  const BotInfo({
    this.description = '',
    this.commands = const [],
    this.menuText = '',
    this.menuUrl = '',
    this.inline = false,
  });
  final String description;
  final List<BotCommand> commands;

  /// The bot's menu button: a mini app the chat opens (empty when it only lists commands).
  final String menuText, menuUrl;
  final bool inline;

  bool get isEmpty => commands.isEmpty && menuUrl.isEmpty;

  factory BotInfo.fromJson(Map<String, dynamic> j) => BotInfo(
    description: messengerStr(j['description']),
    commands: messengerList(
      j['commands'],
      (c) => BotCommand(command: messengerStr(c['command']), description: messengerStr(c['description'])),
    ),
    menuText: messengerStr(j['menu_text']),
    menuUrl: messengerStr(j['menu_url']),
    inline: messengerBool(j['inline']),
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
    return ButtonResult(
      text: messengerStr(j['text']),
      alert: messengerBool(j['alert']),
      url: messengerStr(j['url']),
      webApp: messengerBool(j['web_app']),
      full: messengerBool(j['full']),
    );
  }
}

/// A page of a chat's messages, where the one before it starts, and how far others have read the chat.
typedef HistoryPage = ({List<BridgedMessage> messages, String next, int readMark});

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
    this.mark = 0,
    this.seen = false,
    this.sending = false,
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

  /// Where it stands in the chat when its time is too coarse to say so (0: the time does), and whether it is known to be
  /// seen by itself, on a network that tells of single messages.
  final int mark;
  final bool seen;

  /// Its place against the chat's read mark.
  int get place => mark > 0 ? mark : ts;

  /// The person's, drawn at once and still on its way.
  final bool sending;

  /// What its ticks are drawn from, in a chat that [tells] who read it.
  Receipt receipt({required bool tells}) =>
      Receipt(chat: tells ? chatId : '', place: place, seen: seen, sending: sending);

  /// What the network's bridge added (fi.mau.*, com.beeper.*, org.matrix.msc*): the data a plugin draws from.
  final Map<String, dynamic> native;

  /// What the node's plugins drew for this message (`{above, body, below, media}`), as it came: the node runs the
  /// plugins and sends their result with the message. Read it with `PluginSlots.parse`; null when nothing was drawn.
  final Map<String, dynamic>? plugin;

  DateTime get at => DateTime.fromMillisecondsSinceEpoch(ts);

  /// A copy with a few fields changed: what the app shows at once for an action the network has not confirmed yet.
  BridgedMessage copyWith({
    String? body,
    String? html,
    bool? edited,
    bool? redacted,
    List<BridgedReaction>? reactions,
    BridgedPoll? poll,
    bool? pinned,
    bool? starred,
    bool? seen,
    bool? sending,
  }) => BridgedMessage(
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
    mark: mark,
    seen: seen ?? this.seen,
    sending: sending ?? this.sending,
  );

  factory BridgedMessage.fromJson(Map<String, dynamic> j) => BridgedMessage(
    id: messengerStr(j['id']),
    chatId: messengerStr(j['chat_id']),
    sender: BridgedSender.fromJson(j['sender']),
    kind: messengerStr(j['kind']).isEmpty ? 'text' : messengerStr(j['kind']),
    body: messengerStr(j['body']),
    ts: messengerInt(j['ts']),
    media: j['media'] is Map ? BridgedMedia.fromJson((j['media'] as Map).cast()) : null,
    replyTo: messengerStr(j['reply_to']),
    thread: messengerStr(j['thread']),
    edited: messengerBool(j['edited']),
    redacted: messengerBool(j['redacted']),
    reactions: messengerList(
      j['reactions'],
      (r) => BridgedReaction(
        key: messengerStr(r['key']),
        count: messengerInt(r['count']),
        mine: messengerBool(r['mine']),
        by: [for (final n in (r['by'] as List? ?? const [])) '$n'],
      ),
    ),
    location: messengerStr(j['location']),
    contact: j['contact'] is Map
        ? BridgedContact(
            name: messengerStr((j['contact'] as Map)['name']),
            phone: messengerStr((j['contact'] as Map)['phone']),
          )
        : null,
    html: messengerStr(j['html']),
    poll: j['poll'] is Map ? BridgedPoll.fromJson((j['poll'] as Map).cast()) : null,
    buttons: _buttonRows(j['buttons']),
    keyboard: j['keyboard'] is Map ? BridgedKeyboard.fromJson((j['keyboard'] as Map).cast()) : null,
    forwarded: messengerBool(j['forwarded']),
    viewOnce: messengerBool(j['view_once']),
    pinned: messengerBool(j['pinned']),
    starred: messengerBool(j['starred']),
    expiresAt: messengerInt(j['expires_at']),
    mark: messengerInt(j['mark']),
    seen: messengerBool(j['seen']),
    native: j['native'] is Map ? (j['native'] as Map).cast<String, dynamic>() : const {},
    plugin: j['plugin'] is Map && (j['plugin'] as Map).isNotEmpty ? (j['plugin'] as Map).cast<String, dynamic>() : null,
  );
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

/// What became of a forward to one chat, as the node tells it.
class ForwardResult {
  const ForwardResult({
    required this.to,
    required this.ok,
    this.mode = '',
    this.sent = 0,
    this.error = '',
    this.skipped = 0,
  });
  final String to;
  final bool ok;

  /// `native` (the network's own forward) or `copy` (sent again as new messages).
  final String mode;
  final int sent;
  final String error;

  /// How many messages a copy could not carry over (deleted, view-once, animated stickers).
  final int skipped;

  factory ForwardResult.fromJson(Map<String, dynamic> j) => ForwardResult(
    to: messengerStr(j['to']),
    ok: j['ok'] == true,
    mode: messengerStr(j['mode']),
    sent: (j['sent'] is num) ? (j['sent'] as num).toInt() : 0,
    error: messengerStr(j['error']),
    skipped: (j['skipped'] is List) ? (j['skipped'] as List).length : 0,
  );
}
