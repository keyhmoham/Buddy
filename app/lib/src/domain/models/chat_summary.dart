import '../../core/brand/brand.dart';
import '../../core/l10n/l10n.dart';
import 'receipt.dart';

/// The other side of a direct chat: a person or an agent.
class ChatPeer {
  const ChatPeer({
    required this.id,
    this.handle = '',
    this.name = '',
    this.kind = 'user',
    this.botId = '',
    this.avatar = '',
  });

  final String id;
  final String handle;
  final String name;

  /// "user" or "bot".
  final String kind;

  /// The bot record id when the peer is an agent (what mentions address).
  final String botId;
  final String avatar;

  bool get isAgent => kind == 'bot';
  String get displayName => name.isNotEmpty
      ? name
      : handle.isNotEmpty
      ? '@$handle'
      : appL10n.conversation;

  factory ChatPeer.fromJson(Map<String, dynamic> json) => ChatPeer(
    id: '${json['id'] ?? ''}',
    handle: '${json['handle'] ?? ''}',
    name: '${json['display_name'] ?? ''}',
    kind: '${json['kind'] ?? 'user'}',
    botId: '${json['bot_id'] ?? ''}',
    avatar: '${json['avatar'] ?? ''}',
  );
}

/// Whether [name] is what the node calls a person's own space. Accounts made
/// before the app was renamed from Aseman to Tooti keep "Aseman" on the node,
/// and still older ones "Saved Messages", so all three are recognised.
bool isPersonalSpaceName(String name) => name == 'Tooti' || name == 'Aseman' || name == 'Saved Messages';

/// One conversation of the messenger (`users.dm_threads` for directs, or a
/// project room): a direct chat with a peer, or a room of one of the caller's
/// projects, with its latest message.
class ChatSummary {
  const ChatSummary({
    required this.spaceId,
    required this.roomId,
    this.direct = false,
    this.spaceName = '',
    this.spaceAvatar = '',
    this.roomName = '',
    this.peer,
    this.lastBody = '',
    this.lastSenderId = '',
    this.lastSenderName = '',
    this.lastAttachments = 0,
    this.lastReceipt,
    this.updatedAt,
    this.unread = 0,
    this.working = false,
    this.role = '',
    this.pinnedAt,
    this.saved = false,
    this.home = false,
    this.blocked = false,
    this.canSend = true,
    this.typing = false,
    this.network = '',
    this.imageUrl = '',
    this.muted = false,
  });

  final String spaceId;
  final String roomId;
  final bool direct;
  final String spaceName;

  /// The project's picture (a stored file's id), "" when it has none.
  final String spaceAvatar;
  final String roomName;
  final ChatPeer? peer;
  final String lastBody;
  final String lastSenderId;
  final String lastSenderName;
  final int lastAttachments;

  /// Whether the latest message was seen; null when the caller did not write it.
  final Receipt? lastReceipt;
  final DateTime? updatedAt;
  final int unread;
  final bool working;

  /// The caller's role in the chat's space ("owner", "admin", "member", ...).
  final String role;

  /// When the caller pinned the chat to the top of their list (null: not pinned).
  final DateTime? pinnedAt;

  /// The caller's personal Tooti chat: the direct chat with themselves.
  final bool saved;

  /// Whether this Direct is also the caller's home workspace (personal computer).
  final bool home;

  /// Whether the caller blocked the other side of a direct chat, and whether
  /// anyone can write in it (false when either side blocked the other).
  final bool blocked;
  final bool canSend;

  /// Whether someone else is typing in it right now.
  final bool typing;

  /// The messenger this chat is on ("whatsapp", "telegram", ...) when it is a
  /// bridged chat, "" for Decillion's own chats. A bridged chat's [roomId] is
  /// its gateway chat id and its [spaceId] is `bridge:<network>[:<workspace>]`.
  final String network;

  /// Its picture, as a URL the app can load (bridged chats only).
  final String imageUrl;

  /// Whether the caller muted the chat's notifications (its row shows a crossed bell; counts still count).
  final bool muted;

  bool get isBridged => network.isNotEmpty;

  /// Changes whenever something a chat row shows changes: lets a list keep the screen as it is when the answer is the same
  /// as the last one, instead of rebuilding a list of hundreds of rows for nothing.
  int get signature => Object.hashAll([
    spaceId,
    roomId,
    direct,
    spaceName,
    spaceAvatar,
    roomName,
    peer?.id,
    peer?.name,
    peer?.avatar,
    peer?.handle,
    peer?.kind,
    peer?.botId,
    lastBody,
    lastSenderId,
    lastSenderName,
    lastAttachments,
    lastReceipt,
    updatedAt,
    unread,
    working,
    role,
    pinnedAt,
    saved,
    home,
    blocked,
    canSend,
    typing,
    network,
    imageUrl,
    muted,
  ]);
  bool get pinned => pinnedAt != null;
  bool get canManage => role == 'owner' || role == 'admin';

  /// Whether the caller may delete other people's messages: a project's
  /// managers may; in a direct chat nobody moderates the other side.
  bool get canModerate => !direct && canManage;
  String get key => '$spaceId/$roomId';

  /// What a pin, a mute and a read of this chat are kept under: the chat of a
  /// messenger, the other side of a direct chat, or the project. Unlike [key]
  /// it stays when the project speaks in another room.
  String get id => isBridged
      ? roomId
      : direct
      ? peer?.id ?? roomId
      : spaceId;

  /// Whether something was written in it after [time].
  bool spokeAfter(DateTime time) => updatedAt?.isAfter(time) ?? false;

  /// Personal Tooti = home: flagged [saved]/[home], or a Direct whose space
  /// is still named Tooti / legacy "Saved Messages".
  bool get isTooti => saved || home || (direct && isPersonalSpaceName(spaceName));

  String get title => isTooti
      ? appL10n.decillionAssistant(Brand.shown)
      : direct
      ? (peer?.displayName ?? 'Direct chat')
      : roomName;

  ChatSummary copyWith({
    ChatPeer? peer,
    DateTime? pinnedAt,
    bool clearPin = false,
    bool? blocked,
    bool? canSend,
    int? unread,
    bool? muted,
    bool? working,
    bool? typing,
  }) => ChatSummary(
    spaceId: spaceId,
    roomId: roomId,
    direct: direct,
    spaceName: spaceName,
    spaceAvatar: spaceAvatar,
    roomName: roomName,
    peer: peer ?? this.peer,
    lastBody: lastBody,
    lastSenderId: lastSenderId,
    lastSenderName: lastSenderName,
    lastAttachments: lastAttachments,
    lastReceipt: lastReceipt,
    updatedAt: updatedAt,
    unread: unread ?? this.unread,
    working: working ?? this.working,
    role: role,
    pinnedAt: clearPin ? null : pinnedAt ?? this.pinnedAt,
    saved: saved,
    home: home,
    blocked: blocked ?? this.blocked,
    canSend: canSend ?? this.canSend,
    typing: typing ?? this.typing,
    network: network,
    imageUrl: imageUrl,
    muted: muted ?? this.muted,
  );

  /// [me] is the caller, whose own last message has a receipt.
  factory ChatSummary.fromJson(Map<String, dynamic> json, {String me = ''}) {
    final last = json['last'] is Map ? (json['last'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final sender = last['sender'] is Map ? (last['sender'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final peer = json['peer'] is Map ? ChatPeer.fromJson((json['peer'] as Map).cast<String, dynamic>()) : null;
    // Decillion Expo `users.dm_threads` rows are DirectThread: peer + last
    // (from_id/to_id, no space_id/room_id). Treat those as directs.
    final isDirectThread =
        peer != null &&
        '${json['space_id'] ?? ''}'.isEmpty &&
        '${json['room_id'] ?? ''}'.isEmpty &&
        json['kind'] != 'room';
    final direct = json['kind'] == 'direct' || isDirectThread;
    final peerId = peer?.id ?? '';
    // Expo may send a file list, a count, or omit the field — never `as num?`
    // on an arbitrary JSON value (that throws and blanked the chats list).
    final lastAttachments = switch (last['attachments']) {
      final List<dynamic> list => list.length,
      final num n => n.toInt(),
      final String s => int.tryParse(s.trim()) ?? 0,
      _ => 0,
    };
    final lastAt = DateTime.tryParse('${last['created_at'] ?? last['sent_at'] ?? json['updated_at'] ?? ''}')?.toLocal();
    final lastSender = '${sender['id'] ?? last['from_id'] ?? ''}';
    final peerRead = DateTime.tryParse('${json['peer_read_at'] ?? ''}');
    final saved = json['saved'] == true || (direct && isPersonalSpaceName('${json['space_name'] ?? ''}'));
    final home = json['home'] == true;
    return ChatSummary(
      // Expo DMs have no space/room: key the chat by peer id.
      spaceId: '${json['space_id'] ?? ''}',
      roomId: '${json['room_id'] ?? (direct ? peerId : '')}',
      direct: direct,
      spaceName: '${json['space_name'] ?? ''}',
      spaceAvatar: '${json['space_avatar'] ?? ''}',
      roomName: '${json['room_name'] ?? ''}',
      peer: peer,
      lastBody: '${last['body'] ?? ''}',
      lastSenderId: lastSender,
      lastSenderName: sender.isNotEmpty ? ChatPeer.fromJson(sender).displayName : '',
      lastAttachments: lastAttachments,
      // Nobody else reads the person's own notes.
      lastReceipt: me.isEmpty || lastSender != me || lastAt == null || !direct || saved || home || peerId == me
          ? null
          : Receipt(chat: peerId, place: Receipt.placeAt(lastAt), seen: peerRead != null && !lastAt.isAfter(peerRead)),
      updatedAt: lastAt,
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      working: json['working'] == true,
      role: '${json['role'] ?? ''}',
      pinnedAt: DateTime.tryParse('${json['pinned_at'] ?? ''}')?.toLocal(),
      saved: saved,
      home: home,
      blocked: json['blocked'] == true,
      canSend: json['can_send'] != false,
      typing: json['typing'] == true || json['peer_typing'] == true,
    );
  }
}
