import 'dart:async';

import '../../../domain/models/app_notification.dart';
import '../../../domain/models/invitation.dart';
import '../../../domain/models/space.dart';
import 'auth_api.dart';
import 'buddy_api.dart';

/// Spaces, their members and rooms.
mixin SpacesApi on BuddyApi, AuthApi {
  /// The latest notifications of the signed-in user, newest first, and how
  /// many of them are unread.
  Future<({List<AppNotification> items, int unread})> fetchNotifications(
      {int limit = 30}) async {
    final resp = await client.call('users', 'notifications_list',
        body: {'limit': limit});
    final body = (resp.body as Map?) ?? const {};
    final list = body['notifications'] as List? ?? const [];
    return (
      items: list
          .whereType<Map<String, dynamic>>()
          .map(AppNotification.fromJson)
          .toList(),
      unread: (body['unread'] as num?)?.toInt() ?? 0,
    );
  }

  /// Marks every notification of the signed-in user read.
  Future<void> markNotificationsRead() async {
    await client.call('users', 'notifications_read');
  }

  /// Projects the caller belongs to (multi-room workspaces and single-room
  /// projects). Omits direct chats — those are the messenger's `dm_threads`.
  ///
  /// Do not send `kind: workspace`: on Decillion that means multi-room only
  /// and drops single-room projects. Empty kind = every project (Expo default).
  Future<List<Workspace>> fetchSpaces({int limit = 100, int offset = 0}) async {
    final resp = await readBody('spaces', 'space_list', body: {
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['spaces'] as List? ?? [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((row) => Workspace.fromJson(row.cast<String, dynamic>()))
        .toList();
  }

  /// Create a project. Expo compose default is `kind: "room"` (one conversation
  /// + threads); workspaces are multi-room.
  Future<Workspace> createSpace(String name, String description,
      {String kind = 'room'}) async {
    final resp = await client.call('spaces', 'space_create', body: {
      'name': name,
      'description': description,
      if (kind.isNotEmpty) 'kind': kind,
    });
    final m = resp.body as Map<String, dynamic>;
    return Workspace(
      id: m['space_id'] as String? ?? '',
      ownerId: session?.accountId ?? '',
      name: name,
      description: description,
    );
  }

  /// Fetch a single space by id (`spaces.space_get`).
  Future<Workspace> fetchSpace(String spaceId) async {
    final resp =
        await client.call('spaces', 'space_get', body: {'space': spaceId});
    final m = resp.body as Map<String, dynamic>;
    return Workspace(
      id: m['id'] as String? ?? spaceId,
      ownerId: m['owner_id'] as String? ?? '',
      name: m['name'] as String? ?? '',
      description: m['description'] as String? ?? '',
      public: m['public'] as bool? ?? false,
      avatar: m['avatar'] as String? ?? '',
    );
  }

  /// Update a space's name / description / visibility (`spaces.space_update`).
  Future<void> updateSpace(String spaceId,
      {String? name, String? description, bool? public}) async {
    await client.call('spaces', 'space_update', body: {
      'space': spaceId,
      if (name != null && name.isNotEmpty) 'name': name,
      if (description != null && description.isNotEmpty)
        'description': description,
      if (public != null) 'public': public,
    });
  }

  /// Delete a workspace forever (owner only, `spaces.space_delete`).
  Future<void> deleteSpace(String spaceId) async {
    await client.call('spaces', 'space_delete', body: {'space': spaceId});
  }

  /// Leave a workspace (removes the caller's memberships, `spaces.leave`).
  Future<void> leaveSpace(String spaceId) async {
    await client.call('spaces', 'leave', body: {'space': spaceId});
  }

  /// The spaces the person is asked into.
  Future<List<Invitation>> fetchInvitations() async {
    final answer = await actionMap('spaces', 'invitations_list');
    return [
      for (final j in answer['invitations'] as List? ?? const [])
        if (j is Map) Invitation.fromJson(j.cast<String, dynamic>()),
    ];
  }

  Future<void> answerInvitation(String id, {required bool accept}) =>
      actionMap('spaces', accept ? 'invitation_accept' : 'invitation_decline', body: {'invitation': id});

  /// Invite an account to a space (`spaces.invite`); returns the invitation id.
  Future<String> inviteToSpace(String spaceId, String inviteeId,
      {String role = 'member'}) async {
    final resp = await client.call('spaces', 'invite', body: {
      'space': spaceId,
      'invitee': inviteeId,
      if (role.isNotEmpty) 'role': role,
    });
    return ((resp.body as Map?)?['invitation_id'] as String?) ?? '';
  }

  /// Remove a member from a space (`spaces.member_remove`).
  Future<void> removeSpaceMember(String spaceId, String memberId) async {
    await client.call('spaces', 'member_remove', body: {
      'space': spaceId,
      'member': memberId,
    });
  }

  /// Set a member's role in a space (`spaces.member_role`).
  Future<void> setMemberRole(
      String spaceId, String memberId, String role) async {
    await client.call('spaces', 'member_role', body: {
      'space': spaceId,
      'member': memberId,
      'role': role,
    });
  }

  Future<List<WorkspaceRoom>> fetchRoomsForSpace(String spaceId,
      {int limit = 100, int offset = 0}) async {
    final resp = await client.call('spaces', 'room_list', body: {
      'space': spaceId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['rooms'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(WorkspaceRoom.fromJson)
        .toList();
  }

  /// Create a room (`spaces.room_create`: space, name, topic only — Expo SOT).
  Future<WorkspaceRoom> createRoom(String spaceId, String name, String topic,
      {String purpose = '', String icon = '', String color = ''}) async {
    final resp = await client.call('spaces', 'room_create', body: {
      'space': spaceId,
      'name': name,
      if (topic.isNotEmpty) 'topic': topic,
    });
    final m = resp.body as Map<String, dynamic>;
    return WorkspaceRoom(
      id: m['room_id'] as String? ?? '',
      spaceId: spaceId,
      name: name,
      topic: topic,
      purpose: purpose,
      icon: icon,
      color: color,
    );
  }

  /// Delete a room and its messages (`spaces.room_delete`).
  Future<void> deleteRoom(String roomId) async {
    await client.call('spaces', 'room_delete', body: {'room': roomId});
  }

  /// Apply a JSON patch to a space's metadata tree.
  Future<void> patchSpaceMetadata(
      String spaceId, List<Map<String, dynamic>> patch) async {
    await client.call('spaces', 'metadata_patch',
        body: {'space': spaceId, 'patch': patch});
  }
}
