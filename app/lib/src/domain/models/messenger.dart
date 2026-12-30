/// The unified shapes the Decillion node's `messenger` actions speak, for every
/// network alike. What differs between networks is data in these (a chat's
/// [BridgedCaps], a platform's flows), never a different type.
library;

import '../../core/l10n/l10n.dart';
import 'messenger_json.dart';
import 'messenger_message.dart';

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
    this.seenBy = false,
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

  /// Who has read a message can be asked, though the network tells nothing of it by itself.
  final bool seenBy;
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
      reply: messengerBool(j['reply']),
      edit: messengerBool(j['edit']),
      delete: messengerBool(j['delete']),
      reaction: messengerBool(j['reaction']),
      thread: messengerBool(j['thread']),
      files: messengerBool(j['files']),
      maxText: messengerInt(j['max_text']),
      maxFileBytes: messengerInt(j['max_file_bytes']),
      readReceipts: messengerBool(j['read_receipts']),
      seenBy: messengerBool(j['seen_by']),
      typing: messengerBool(j['typing']),
      editMaxAgeSeconds: messengerInt(j['edit_max_age_s']),
      editMaxCount: messengerInt(j['edit_max_count']),
      deleteMaxAgeSeconds: messengerInt(j['delete_max_age_s']),
      deleteForMe: messengerBool(j['delete_for_me']),
      location: messengerBool(j['location']),
      poll: messengerBool(j['poll']),
      pollEnd: messengerBool(j['poll_end']),
      pollHiddenVotes: messengerBool(j['poll_hidden_votes']),
      pollMaxOptions: messengerInt(j['poll_max_options']),
      pollMultipleOnly: messengerBool(j['poll_multiple_choice_only']),
      pollOptionMaxLength: messengerInt(j['poll_option_max_length']),
      reactionLimit: messengerInt(j['reaction_limit']),
      allowedReactions: list(j['allowed_reactions'], messengerStr),
      customEmoji: messengerBool(j['custom_emoji']),
      disappearingMs: list(j['disappearing_ms'], messengerInt),
      formatting: list(j['formatting'], messengerStr),
      image: messengerBool(j['image']),
      video: messengerBool(j['video']),
      audio: messengerBool(j['audio']),
      voice: messengerBool(j['voice']),
      gif: messengerBool(j['gif']),
      sticker: messengerBool(j['sticker']),
      caption: messengerBool(j['caption']),
      buttons: messengerBool(j['buttons']),
      replyKeyboard: messengerBool(j['reply_keyboard']),
      botCommands: messengerBool(j['bot_commands']),
      webApp: messengerBool(j['web_app']),
      forward: messengerBool(j['forward']),
      threadStart: messengerBool(j['thread_start']),
      pinMessage: messengerBool(j['pin_message']),
      silent: messengerBool(j['silent']),
      schedule: messengerBool(j['schedule']),
      viewOnce: messengerBool(j['view_once']),
      setDisappear: messengerBool(j['set_disappear']),
      star: messengerBool(j['star']),
      contact: messengerBool(j['contact']),
      videoNote: messengerBool(j['video_note']),
      locationAs: messengerStr(j['location_as']),
      contactAs: messengerStr(j['contact_as']),
      noSend: messengerBool(j['no_send']),
      noSendWhy: messengerStr(j['no_send_why']),
    );
  }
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
    this.readMark = 0,
    this.last,
    this.activityAt = 0,
    this.request = false,
    this.blocked = false,
    this.caps = const BridgedCaps(),
    this.agentAccess = false,
    this.pinned = false,
    this.pinnedAt = 0,
    this.muted = false,
    this.cleared = false,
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

  /// How far anyone else has read the chat, on the scale of [BridgedMessage.place]; 0 when nobody has, or nobody tells.
  final int readMark;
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

  /// When it was pinned (ms), which orders the pinned chats; 0 when it is not, or when the node does not say.
  final int pinnedAt;

  /// The person cleared all it holds. A chat that is neither cleared nor has a [last] message only left it out.
  final bool cleared;

  /// Set for a chat with a bot: its commands and menu app.
  final BotInfo? bot;

  /// The chat's disappearing-message timer in seconds (0: off).
  final int disappearAfter;

  /// A copy with a few fields changed (the chat list shows an action at once, before the node answers).
  BridgedChat copyWith({
    int? unread,
    BridgedMessage? last,
    bool clearLast = false,
    int? activityAt,
    bool? pinned,
    int? pinnedAt,
    bool? muted,
    int? disappearAfter,
  }) => BridgedChat(
    id: id,
    platform: platform,
    loginId: loginId,
    title: title,
    kind: kind,
    avatar: avatar,
    workspace: workspace,
    members: members,
    unread: unread ?? this.unread,
    readMark: readMark,
    last: clearLast ? null : last ?? this.last,
    activityAt: activityAt ?? this.activityAt,
    request: request,
    blocked: blocked,
    caps: caps,
    agentAccess: agentAccess,
    pinned: pinned ?? this.pinned,
    pinnedAt: pinnedAt ?? this.pinnedAt,
    muted: muted ?? this.muted,
    cleared: cleared,
    bot: bot,
    disappearAfter: disappearAfter ?? this.disappearAfter,
    clearMode: clearMode,
  );

  /// The prefix of an [avatar] that is a Decillion file (the node stores a chat's picture as one): `file/<id>`.
  static const avatarFilePrefix = 'file/';

  factory BridgedChat.fromJson(Map<String, dynamic> j) => BridgedChat(
    id: messengerStr(j['id']),
    platform: messengerStr(j['platform']),
    loginId: messengerStr(j['login_id']),
    title: messengerStr(j['title']).isEmpty ? appL10n.chat : messengerStr(j['title']),
    kind: messengerStr(j['kind']),
    // The node keeps a chat's picture as a Decillion file once it has stored it: that wins over the bridge's token.
    avatar: messengerStr(j['avatar_file']).isNotEmpty
        ? '${BridgedChat.avatarFilePrefix}${messengerStr(j['avatar_file'])}'
        : messengerStr(j['avatar']),
    workspace: messengerStr(j['workspace']),
    members: messengerInt(j['members']),
    unread: messengerInt(j['unread']),
    readMark: messengerInt(j['read_mark']),
    last: j['last'] is Map ? BridgedMessage.fromJson((j['last'] as Map).cast()) : null,
    activityAt: messengerInt(j['activity_at']),
    request: messengerBool(j['request']),
    blocked: messengerBool(j['blocked']),
    caps: BridgedCaps.fromJson(j['caps']),
    agentAccess: messengerBool(j['agent_access']),
    pinned: messengerBool(j['pinned']),
    pinnedAt: messengerInt(j['pinned_at']),
    cleared: messengerBool(j['cleared']),
    muted: messengerBool(j['muted']),
    bot: j['bot'] is Map ? BotInfo.fromJson((j['bot'] as Map).cast()) : null,
    disappearAfter: messengerInt(j['disappear_after_s']),
    clearMode: messengerStr(j['clear_mode']),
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

/// The person's own choices about a chat.
typedef ChatPrefs = ({bool pinned, int pinnedAt, bool muted});

/// One change the node reports.
class GatewayEvent {
  const GatewayEvent(
    this.type, {
    this.chatId = '',
    this.chat,
    this.message,
    this.typing = const [],
    this.snapshot,
    this.platform = '',
    this.state = '',
    this.count = 0,
    this.prefs,
    this.askedAt,
    this.mark = 0,
    this.seen = '',
  });
  final String type;

  /// A `read` event: others have read the chat up to [mark], or, where the network speaks of single messages, the one
  /// whose id is [seen].
  final int mark;
  final String seen;

  /// A `sync` event: which network's chat list it is about, whether it is `syncing` or `idle`,
  /// and how many chats the network has.
  final String platform;
  final String state;
  final int count;
  final String chatId;
  final BridgedChat? chat;
  final BridgedMessage? message;
  final List<String> typing;

  /// The opening `snapshot` event: every chat as it is now, and when it was asked for.
  final List<BridgedChat>? snapshot;
  final DateTime? askedAt;

  /// A `chat_prefs` event: what the person chose for the chat, here or on another device.
  final ChatPrefs? prefs;

  factory GatewayEvent.parse(String type, Map<String, dynamic> j) {
    if (type == 'snapshot') {
      return GatewayEvent(type, snapshot: messengerList(j['chats'], BridgedChat.fromJson));
    }
    return GatewayEvent(
      messengerStr(j['type']).isEmpty ? type : messengerStr(j['type']),
      chatId: messengerStr(j['chat_id']),
      chat: j['chat'] is Map ? BridgedChat.fromJson((j['chat'] as Map).cast()) : null,
      message: j['message'] is Map ? BridgedMessage.fromJson((j['message'] as Map).cast()) : null,
      typing: [for (final t in (j['typing'] as List? ?? const [])) '$t'],
      platform: messengerStr(j['platform']),
      state: messengerStr(j['state']),
      count: j['count'] is num ? (j['count'] as num).toInt() : 0,
      mark: messengerInt(j['mark']),
      seen: messengerStr(j['seen']),
      prefs: switch (j['prefs']) {
        final Map<dynamic, dynamic> p => (
          pinned: messengerBool(p['pinned']),
          pinnedAt: messengerInt(p['pinned_at']),
          muted: messengerBool(p['muted']),
        ),
        _ => null,
      },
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
    platform: messengerStr(j['platform']),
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
    id: messengerStr(j['id']),
    name: messengerStr(j['name']),
    version: messengerStr(j['version']),
    hash: messengerStr(j['hash']),
    networks: [for (final n in (j['networks'] as List? ?? const [])) '$n'],
    hooks: [for (final n in (j['hooks'] as List? ?? const [])) '$n'],
    capabilities: [for (final n in (j['capabilities'] as List? ?? const [])) '$n'],
    size: messengerInt(j['size']),
  );
}

/// The messages of a connected messenger's chat that are being forwarded: the chat they are from, and the network's own
/// version of each, so that the node can forward them itself (inside one account) or copy them (anywhere else).
class ForwardOrigin {
  const ForwardOrigin({required this.chat, required this.messages});
  final BridgedChat chat;
  final List<BridgedMessage> messages;
}
