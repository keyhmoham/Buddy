/// A workspace (space) as returned by the Buddy spaces namespace.
library;

class Workspace {
  const Workspace({
    required this.id,
    required this.ownerId,
    required this.name,
    this.description = '',
    this.public = false,
    this.home = false,
    this.role = '',
    this.avatar = '',
    this.spaceKind = '',
    this.working = false,
    this.seenAt,
    this.unread = 0,
    this.lastRoomId = '',
    this.lastBody = '',
    this.lastSenderId = '',
    this.lastSenderName = '',
    this.lastAt,
    this.lastSeen = false,
  });

  final String id;
  final String ownerId;
  final String name;
  final String description;
  final bool public;
  final bool home;

  /// Caller's role in this space ("owner", "admin", "member", "guest") as
  /// returned by `spaces.space_list`. Empty when unknown.
  final String role;

  bool get isOwner => role == 'owner';

  /// Its owner and admins may change it (its name, its avatar, ...).
  bool get canManage => role == 'owner' || role == 'admin';

  /// The workspace's picture: a stored file's id, "" when it has none.
  final String avatar;

  /// Expo `space_kind`: `workspace` | `room` | `direct` (directs omitted from list).
  final String spaceKind;

  /// From `activity.working` on `spaces.space_list`.
  final bool working;

  /// How far the caller has read this project (`seen_at`).
  final DateTime? seenAt;

  /// How many messages of others came after that.
  final int unread;

  /// Latest conversation activity from `activity.last_message` (Home Rooms row).
  final String lastRoomId;
  final String lastBody;
  final String lastSenderId;
  final String lastSenderName;
  final DateTime? lastAt;

  /// Whether anyone else has read it, when the caller wrote it.
  final bool lastSeen;

  factory Workspace.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? (json['profile'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final activity = json['activity'] is Map
        ? (json['activity'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final last = activity['last_message'] is Map
        ? (activity['last_message'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final sender = last['sender'] is Map ? (last['sender'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final senderName = '${sender['display_name'] ?? ''}'.trim().isNotEmpty
        ? '${sender['display_name']}'.trim()
        : '${sender['handle'] ?? ''}'.trim();
    return Workspace(
      id: json['id'] as String? ?? '',
      ownerId: json['owner_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      public: json['public'] as bool? ?? false,
      home: json['home'] as bool? ?? false,
      role: json['role'] as String? ?? '',
      avatar: '${json['avatar'] ?? profile['avatar'] ?? ''}',
      spaceKind: '${json['space_kind'] ?? ''}',
      working: activity['working'] == true,
      seenAt: DateTime.tryParse('${json['seen_at'] ?? ''}')?.toLocal(),
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      lastRoomId: '${last['room_id'] ?? ''}',
      lastBody: '${last['body'] ?? ''}',
      lastSenderId: '${sender['id'] ?? ''}',
      lastSenderName: senderName,
      lastAt: DateTime.tryParse('${last['created_at'] ?? ''}')?.toLocal(),
      lastSeen: last['seen'] == true,
    );
  }

  /// The same workspace with another avatar.
  Workspace withAvatar(String avatar) => Workspace(
    id: id,
    ownerId: ownerId,
    name: name,
    description: description,
    public: public,
    home: home,
    role: role,
    avatar: avatar,
    spaceKind: spaceKind,
    working: working,
    seenAt: seenAt,
    unread: unread,
    lastRoomId: lastRoomId,
    lastBody: lastBody,
    lastSenderId: lastSenderId,
    lastSenderName: lastSenderName,
    lastAt: lastAt,
    lastSeen: lastSeen,
  );
}

/// A room inside a workspace.
class WorkspaceRoom {
  const WorkspaceRoom({
    required this.id,
    required this.spaceId,
    required this.name,
    this.topic = '',
    this.purpose = '',
    this.icon = '',
    this.color = '',
  });

  final String id;
  final String spaceId;
  final String name;
  final String topic;

  /// What the room is for, and the icon and colour (#rrggbb) it wears.
  final String purpose;
  final String icon;
  final String color;

  factory WorkspaceRoom.fromJson(Map<String, dynamic> json) => WorkspaceRoom(
    id: json['id'] as String? ?? '',
    spaceId: json['space_id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    topic: json['topic'] as String? ?? '',
    purpose: json['purpose'] as String? ?? '',
    icon: json['icon'] as String? ?? '',
    color: json['color'] as String? ?? '',
  );
}

/// Someone in a space: a person, or the account of an agent.
class SpaceMember {
  const SpaceMember({
    required this.id,
    required this.handle,
    this.kind = 'user',
    this.role = 'member',
    this.avatar = '',
  });

  final String id;
  final String handle;
  final String kind;

  /// "owner", "admin", "member" or "guest".
  final String role;
  final String avatar;

  bool get isPerson => kind != 'bot';
  bool get isOwner => role == 'owner';

  factory SpaceMember.fromJson(Map<String, dynamic> json) => SpaceMember(
    id: '${json['member_id'] ?? json['account_id'] ?? json['id'] ?? ''}',
    handle: json['handle'] as String? ?? '',
    kind: json['kind'] as String? ?? 'user',
    role: json['role'] as String? ?? 'member',
    avatar: '${json['avatar'] ?? ''}',
  );
}
