import 'dart:convert';

import 'chat_summary.dart';
import 'uploaded_file.dart';

/// A conversation thread of a room (`spaces.thread_list`): its own message
/// history and its own context for the room's agents. The room itself is its
/// main thread ([isMain]); threads are addressed like rooms by their [id].
class RoomThread {
  const RoomThread({
    required this.id,
    required this.title,
    this.roomId = '',
    this.isMain = false,
    this.updatedAt,
    this.lastBody = '',
    this.lastAt,
  });

  final String id;
  final String title;

  /// The room the thread belongs to.
  final String roomId;
  final bool isMain;
  final DateTime? updatedAt;

  /// The newest message, for the thread list.
  final String lastBody;
  final DateTime? lastAt;

  /// When something last happened in it.
  DateTime? get activeAt => lastAt ?? updatedAt;

  factory RoomThread.fromJson(
    Map<String, dynamic> json, {
    bool isMain = false,
  }) {
    final last = json['last'] is Map
        ? (json['last'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return RoomThread(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? (isMain ? 'Main' : 'Thread'),
      roomId: json['room_id'] as String? ?? '',
      isMain: isMain,
      updatedAt: DateTime.tryParse('${json['updated_at'] ?? ''}')?.toLocal(),
      lastBody: last['body'] as String? ?? '',
      lastAt: DateTime.tryParse('${last['created_at'] ?? ''}')?.toLocal(),
    );
  }
}

/// A room message as returned by spaces.message_list.
/// One emoji reaction on a message (users.dm_react / reactions JSON).
class MessageReaction {
  const MessageReaction({required this.userId, required this.emoji});
  final String userId;
  final String emoji;
}

class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.spaceId,
    required this.roomId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.kind = 'message',
    this.mentions = const [],
    this.attachments = const [],
    this.senderName = '',
    this.senderIsAgent = false,
    this.agentId = '',
    this.senderAvatar = '',
    this.replyTo = '',
    this.editedAt,
    this.reactions = const [],
    this.directId = '',
  });

  final String id;
  final String spaceId;
  final String roomId;
  final String senderId;
  final String body;
  final DateTime createdAt;

  /// "message" (normal conversation) or "log" (agentic-flow content rendered as
  /// a collapsible section, e.g. buddy's plans/dispatches/tool outputs).
  final String kind;

  /// Explicitly mentioned member ids (users and agents) attached to the
  /// message; mentioned agents are triggered to respond.
  final List<String> mentions;

  /// Files attached to this message (photos, gifs, audio, voice, video,
  /// documents). Each entry carries its own metadata + streaming content url.
  final List<UploadedFile> attachments;

  /// The sender's display name and whether it is a bot, as the node resolved
  /// them when listing the room (empty when it did not).
  final String senderName;
  final bool senderIsAgent;

  /// Set when an agent (the personal assistant) wrote this message even
  /// though it is stored under the user's own account (saved-messages chat).
  final String agentId;

  /// The sender's picture (a stored file's id), "" when it has none.
  final String senderAvatar;

  /// The message of the room this one answers (empty when none).
  final String replyTo;

  /// When its sender last changed it (null when never).
  final DateTime? editedAt;

  /// Emoji reactions when the payload carries them (users.dm_list).
  final List<MessageReaction> reactions;

  /// users.directs row id when known (distinct from the spaces room message
  /// id). dm_react / dm_hide / dm_keep need this; empty for space-only rows.
  final String directId;

  bool get edited => editedAt != null;

  /// Message pages can rotate at the same length or enrich an existing
  /// attachment. Compare visible content rather than only the oldest ID.
  bool hasSameContentAs(RoomMessage other) =>
      id == other.id &&
      senderId == other.senderId &&
      body == other.body &&
      kind == other.kind &&
      createdAt == other.createdAt &&
      replyTo == other.replyTo &&
      editedAt == other.editedAt &&
      directId == other.directId &&
      _sameList(mentions, other.mentions, (a, b) => a == b) &&
      _sameList(
        reactions,
        other.reactions,
        (a, b) => a.userId == b.userId && a.emoji == b.emoji,
      ) &&
      _sameList(
        attachments,
        other.attachments,
        (a, b) =>
            a.id == b.id &&
            a.name == b.name &&
            a.mime == b.mime &&
            a.size == b.size &&
            a.contentUrl == b.contentUrl,
      );

  static bool _sameList<T>(
    List<T> left,
    List<T> right,
    bool Function(T, T) equal,
  ) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (!equal(left[i], right[i])) return false;
    }
    return true;
  }

  factory RoomMessage.fromJson(Map<String, dynamic> json) => RoomMessage(
    id: json['id'] as String? ?? '',
    spaceId: json['space_id'] as String? ?? '',
    roomId: json['room_id'] as String? ?? '',
    // Expo DirectMessage uses from_id; room messages use sender_id / sender.
    senderId: json['sender_id'] as String? ?? json['from_id'] as String? ?? '',
    body: json['deleted'] == true ? '' : (json['body'] as String? ?? ''),
    kind: json['kind'] as String? ?? 'message',
    createdAt:
        DateTime.tryParse(
          json['created_at'] as String? ?? json['sent_at'] as String? ?? '',
        ) ??
        DateTime.now(),
    mentions: _strings(json['mentions']),
    attachments: _attachments(json['attachments']),
    senderName: _senderName(json['sender']),
    senderIsAgent:
        (json['sender'] is Map && json['sender']['kind'] == 'bot') ||
        '${json['agent_id'] ?? ''}'.isNotEmpty,
    agentId: '${json['agent_id'] ?? ''}',
    senderAvatar: json['sender'] is Map
        ? '${json['sender']['avatar'] ?? ''}'
        : '',
    replyTo: json['reply_to'] as String? ?? '',
    editedAt: DateTime.tryParse(json['edited_at'] as String? ?? ''),
    reactions: _reactions(json['reactions']),
    directId:
        json['direct_id'] as String? ??
        (json['users_direct_id'] as String? ?? ''),
  );

  static List<MessageReaction> _reactions(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final r in raw)
        if (r is Map)
          MessageReaction(
            userId: '${r['user_id'] ?? ''}',
            emoji: '${r['emoji'] ?? ''}',
          ),
    ].where((r) => r.emoji.isNotEmpty).toList();
  }

  static String _senderName(dynamic sender) {
    if (sender is! Map) return '';
    final name = '${sender['display_name'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    final handle = '${sender['handle'] ?? ''}'.trim();
    return handle.isEmpty ? '' : '@$handle';
  }

  static List<String> _strings(dynamic raw) {
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return const [];
  }

  static List<UploadedFile> _attachments(dynamic raw) {
    if (raw is! List) return const [];
    final out = <UploadedFile>[];
    for (final item in raw) {
      if (item is! Map) continue;
      try {
        out.add(UploadedFile.fromJson(Map<String, dynamic>.from(item)));
      } catch (_) {}
    }
    return out;
  }
}

/// A direct/packet message from the message namespace.
class Packet {
  const Packet({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.kind,
    required this.status,
    this.body = '',
    this.payload = '',
    this.correlationId = '',
    this.repliedAt,
  });

  final String id;
  final String fromId;
  final String toId;
  final String kind; // message | ask | response
  final String status; // sent | requested | answered | failed
  final String body;
  final String payload;
  final String correlationId;
  final DateTime? repliedAt;

  bool get isAsk => kind == 'ask';
  bool get isAnswered => status == 'answered';
  bool get isRequested => status == 'requested';

  factory Packet.fromJson(Map<String, dynamic> json) => Packet(
    id: json['id'] as String? ?? '',
    fromId: json['from_id'] as String? ?? '',
    toId: json['to_id'] as String? ?? '',
    kind: json['kind'] as String? ?? 'message',
    status: json['status'] as String? ?? 'sent',
    body: json['body'] as String? ?? '',
    payload: json['payload'] as String? ?? '',
    correlationId: json['correlation_id'] as String? ?? '',
    repliedAt: DateTime.tryParse(json['replied_at'] as String? ?? ''),
  );
}

/// One superseded wording of a room message (`spaces.message_edits`).
class MessageEditVersion {
  const MessageEditVersion({
    required this.body,
    required this.at,
    this.id = '',
  });

  final String id;
  final String body;

  /// When this body was current until (replaced_at), or when the current
  /// body was last set (edited_at / created_at).
  final DateTime at;

  factory MessageEditVersion.fromJson(
    Map<String, dynamic> json,
  ) => MessageEditVersion(
    id: '${json['id'] ?? ''}',
    body: json['body'] as String? ?? '',
    at:
        DateTime.tryParse(
          '${json['replaced_at'] ?? json['edited_at'] ?? json['created_at'] ?? ''}',
        ) ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Current body plus earlier wording of an edited room message.
class MessageEditHistory {
  const MessageEditHistory({
    required this.messageId,
    required this.current,
    this.previous = const [],
  });

  final String messageId;
  final MessageEditVersion current;

  /// Earlier bodies, newest superseded first.
  final List<MessageEditVersion> previous;

  factory MessageEditHistory.fromJson(Map<String, dynamic> json) {
    final currentRaw = json['current'];
    final currentMap = currentRaw is Map
        ? Map<String, dynamic>.from(currentRaw)
        : <String, dynamic>{};
    return MessageEditHistory(
      messageId: json['message_id'] as String? ?? '',
      current: MessageEditVersion.fromJson(currentMap),
      previous: [
        for (final row in json['previous'] as List? ?? const [])
          if (row is Map)
            MessageEditVersion.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }
}

/// A conversation as `spaces.message_list` (rooms) or `users.dm_list`
/// (directs) reads it: messages, who is working/typing and, for a direct chat,
/// how far the other side has read and whether anyone can write.
class RoomChatPage {
  const RoomChatPage({
    this.messages = const [],
    this.working = '',
    this.workingDetail = '',
    this.typing = const [],
    this.peerSeenAt,
    this.blocked = false,
    this.canSend = true,
    this.saved = false,
    this.hasMore = false,
  });

  final List<RoomMessage> messages;
  final String working;
  final String workingDetail;

  /// Display names of the others typing in the room now.
  final List<String> typing;
  final DateTime? peerSeenAt;
  final bool blocked;
  final bool canSend;
  final bool saved;

  /// True when older messages than [messages] still exist on the node.
  final bool hasMore;

  RoomChatPage copyWith({
    List<RoomMessage>? messages,
    String? working,
    String? workingDetail,
    List<String>? typing,
    DateTime? peerSeenAt,
    bool? blocked,
    bool? canSend,
    bool? saved,
    bool? hasMore,
  }) => RoomChatPage(
    messages: messages ?? this.messages,
    working: working ?? this.working,
    workingDetail: workingDetail ?? this.workingDetail,
    typing: typing ?? this.typing,
    peerSeenAt: peerSeenAt ?? this.peerSeenAt,
    blocked: blocked ?? this.blocked,
    canSend: canSend ?? this.canSend,
    saved: saved ?? this.saved,
    hasMore: hasMore ?? this.hasMore,
  );

  /// Whether [other] looks the same on screen.
  bool sameAs(RoomChatPage other) =>
      messages.length == other.messages.length &&
      messages.indexed.every((m) => m.$2.hasSameContentAs(other.messages[m.$1])) &&
      working == other.working &&
      workingDetail == other.workingDetail &&
      typing.join('\n') == other.typing.join('\n') &&
      peerSeenAt == other.peerSeenAt &&
      blocked == other.blocked &&
      canSend == other.canSend &&
      hasMore == other.hasMore;

  /// This page with the newest messages read again as [newest]. Older ones that
  /// were scrolled to stay, and so does whether there are older ones still.
  RoomChatPage withNewest(RoomChatPage newest) {
    final all = mergeNewestRoomMessages(messages, newest.messages);
    return newest.copyWith(messages: all, hasMore: all.length > newest.messages.length ? hasMore : newest.hasMore);
  }

  /// This page with the messages before its oldest.
  RoomChatPage withOlder(RoomChatPage older) =>
      copyWith(messages: mergeOlderRoomMessages(messages, older.messages), hasMore: older.hasMore);

  factory RoomChatPage.fromJson(Map<String, dynamic> json) => RoomChatPage(
    messages: _messages(json['messages']),
    working:
        json['working'] as String? ??
        ((json['agents_working'] is List &&
                (json['agents_working'] as List).isNotEmpty)
            ? 'working'
            : ''),
    workingDetail: json['working_detail'] as String? ?? '',
    typing: [
      for (final t in json['typing'] as List? ?? const [])
        if (t is Map) ChatPeer.fromJson(t.cast<String, dynamic>()).displayName,
      // Expo DirectConversation: peer_typing bool, not a typing list.
      if (json['peer_typing'] == true) '…',
    ],
    peerSeenAt: DateTime.tryParse(
      '${json['peer_seen_at'] ?? json['peer_read_at'] ?? ''}',
    ),
    blocked: json['blocked'] == true,
    canSend: json['can_send'] != false,
    saved: json['saved'] == true,
    hasMore: json['has_more'] == true,
  );

  /// Skip a bad row instead of blanking the whole DM (one throw → grey
  /// [ErrorWidget] over the message list in release).
  static List<RoomMessage> _messages(dynamic raw) {
    if (raw is! List) return const [];
    final out = <RoomMessage>[];
    for (final item in raw) {
      if (item is! Map) continue;
      // Widgets agents once posted into the chat (kind "ui"): tools'
      // interfaces now open on the room's desk instead.
      if (item['kind'] == 'ui') continue;
      try {
        out.add(RoomMessage.fromJson(Map<String, dynamic>.from(item)));
      } catch (_) {}
    }
    return out;
  }
}

/// Sorts room messages oldest→newest. For one time, a Decillion room's messages go by id (its ids grow with time); a bridged
/// chat's (no space) keep the order they were given in, or, when both ids are plain numbers (Telegram's, which grow), go by
/// number: a network's ids are random (WhatsApp's), and as text "9" sorts after "10". The sort is stable on purpose: Dart's is
/// not, for a long list.
List<RoomMessage> sortRoomMessages(List<RoomMessage> messages) {
  final order = [for (var i = 0; i < messages.length; i++) i]
    ..sort((i, j) {
      final a = messages[i], b = messages[j];
      final c = a.createdAt.compareTo(b.createdAt);
      if (c != 0) return c;
      if (a.spaceId.isNotEmpty || b.spaceId.isNotEmpty) return a.id.compareTo(b.id);
      final x = int.tryParse(a.id), y = int.tryParse(b.id);
      if (x != null && y != null && x != y) return x.compareTo(y);
      return i.compareTo(j);
    });
  return [for (final i in order) messages[i]];
}

/// Merges a newest [page] from `message_list` into [existing], keeping any
/// older messages already loaded and replacing the overlapping window so
/// edits and deletes in that window apply.
List<RoomMessage> mergeNewestRoomMessages(
  List<RoomMessage> existing,
  List<RoomMessage> page,
) {
  if (page.isEmpty) return existing;
  if (existing.isEmpty) return sortRoomMessages(page);
  var oldestInPage = page.first.createdAt;
  for (final m in page) {
    if (m.createdAt.isBefore(oldestInPage)) oldestInPage = m.createdAt;
  }
  // Strictly older than the page's oldest: history already scrolled into.
  // Everything from that instant onward is the page (rotations and deletes).
  final older = [
    for (final m in existing)
      if (m.createdAt.isBefore(oldestInPage)) m,
  ];
  return sortRoomMessages([...older, ...page]);
}

/// Prepends an older [page] (messages before what the client already holds).
List<RoomMessage> mergeOlderRoomMessages(
  List<RoomMessage> existing,
  List<RoomMessage> page,
) {
  if (page.isEmpty) return existing;
  final ids = {for (final m in existing) m.id};
  return sortRoomMessages([
    for (final m in page)
      if (!ids.contains(m.id)) m,
    ...existing,
  ]);
}
