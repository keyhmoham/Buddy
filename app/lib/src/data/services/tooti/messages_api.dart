import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/brand/brand.dart';
import '../../../core/l10n/l10n.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/receipt.dart';
import '../../../domain/models/room_message.dart';
import '../../../domain/models/uploaded_file.dart';
import 'files_api.dart';
import 'spaces_api.dart';
import 'tooti_api.dart';

/// Chats, room threads and the messages in them.
mixin MessagesApi on TootiApi, SpacesApi, FilesApi {
  /// Personal DMs (`users.dm_threads`). Expo Home Personal drops `saved`
  /// (Decillion / self notes) — those live on the Tooti tab. [kind] of
  /// `"room"` is empty here; use [fetchProjectChats] for Rooms.
  Future<List<ChatSummary>> fetchChats({String kind = '', String query = '', bool includeSaved = false}) async {
    if (kind == 'room') return const [];
    final resp = await readBody('users', 'dm_threads', body: {'limit': 50});
    final list = (resp.body as Map?)?['threads'] as List? ?? [];
    var chats = <ChatSummary>[];
    for (final row in list.whereType<Map<dynamic, dynamic>>()) {
      try {
        final chat = ChatSummary.fromJson(row.cast<String, dynamic>(), me: session?.accountId ?? '');
        if (includeSaved || !chat.isTooti) chats.add(chat);
      } catch (_) {
        // Skip a bad thread — one corrupt last-message must not blank Chats.
      }
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      chats = [
        for (final c in chats)
          if (_chatMatchesQuery(c, q)) c,
      ];
    }
    return chats;
  }

  /// Home Rooms rows from `spaces.space_list` (Expo projects — not DM threads).
  /// Skips `home` and any `direct` kind. One row per project.
  Future<List<ChatSummary>> fetchProjectChats() async {
    final spaces = await fetchSpaces();
    final pins = await projectPins();
    return [
      for (final s in spaces)
        if (!s.home && s.spaceKind != 'direct')
          ChatSummary(
            spaceId: s.id,
            roomId: s.lastRoomId,
            direct: false,
            spaceName: s.name,
            spaceAvatar: s.avatar,
            roomName: s.name,
            lastBody: s.lastBody,
            lastSenderId: s.lastSenderId,
            lastSenderName: s.lastSenderName,
            lastReceipt: s.lastAt == null || s.lastSenderId.isEmpty || s.lastSenderId != session?.accountId
                ? null
                : Receipt(chat: s.lastRoomId, place: Receipt.placeAt(s.lastAt!), seen: s.lastSeen),
            updatedAt: s.lastAt,
            unread: s.unread,
            working: s.working,
            role: s.role,
            pinnedAt: pins[s.id],
          ),
    ];
  }

  /// The projects the person pinned and when (`spaces.pins_get`).
  Future<Map<String, DateTime>> projectPins() async {
    final resp = await readBody('spaces', 'pins_get');
    final body = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    final ids = [for (final id in body['ids'] as List? ?? const []) '$id'];
    final times = body['pinned_at'] as Map? ?? const {};
    return {
      // A node that does not say when still says in which order.
      for (final (i, id) in ids.indexed)
        id: DateTime.tryParse('${times[id] ?? ''}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(ids.length - i),
    };
  }

  /// Pins a project or takes its pin off, and leaves the others alone
  /// (`spaces.space_pin`).
  Future<void> pinProject(String spaceId, bool pinned) =>
      client.call('spaces', 'space_pin', body: {'space': spaceId, 'pinned': pinned});

  bool _chatMatchesQuery(ChatSummary c, String q) {
    final peer = c.peer;
    final hay = [c.title, peer?.name ?? '', peer?.handle ?? '', peer?.id ?? '', c.lastBody].join(' ').toLowerCase();
    return hay.contains(q);
  }

  /// Opens the direct chat with a person or an agent ([peer] is an account or
  /// bot id). Resolves bot→account via `spaces.direct_open` (desk / facility
  /// space + peer kind/bot_id), then loads the conversation with
  /// `users.dm_list` — same transport Expo uses for messages.
  Future<ChatSummary> openDirect(String peer) async {
    var peerMap = <String, dynamic>{'id': peer};
    var spaceId = '';
    var roomId = '';
    var spaceName = '';
    var role = '';
    var saved = false;
    var home = false;
    try {
      final opened = await client.call('spaces', 'direct_open', body: {'peer': peer});
      final o = (opened.body as Map?)?.cast<String, dynamic>() ?? const {};
      if (o['peer'] is Map) {
        peerMap = (o['peer'] as Map).cast<String, dynamic>();
      }
      spaceId = '${o['space_id'] ?? ''}';
      roomId = '${o['room_id'] ?? ''}';
      spaceName = '${o['space_name'] ?? ''}';
      role = '${o['role'] ?? ''}';
      saved = o['saved'] == true;
      home = o['home'] == true;
    } catch (_) {}
    final accountPeer = '${peerMap['id'] ?? peer}';
    final resp = await client.call('users', 'dm_list', body: {'peer': accountPeer, 'limit': 1});
    final m = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    final msgs = m['messages'] as List? ?? const [];
    final last = msgs.isNotEmpty && msgs.last is Map
        ? (msgs.last as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return ChatSummary.fromJson({
      'peer': peerMap,
      'last': last,
      'space_id': spaceId,
      'room_id': roomId.isNotEmpty ? roomId : accountPeer,
      'space_name': spaceName,
      'kind': 'direct',
      'role': role,
      'saved': saved,
      'home': home,
      'blocked': m['blocked'] == true,
      'can_send': m['can_send'] != false,
      'typing': m['peer_typing'] == true,
      'pinned_at': m['pinned_at'],
    });
  }

  /// The built-in chat assistant people @mention as `@decillion`
  /// (`users.dm_assistant`). Null when the node has none configured.
  Future<Bot?> fetchDmAssistant() async {
    final resp = await client.call('users', 'dm_assistant');
    final m = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    final botId = '${m['bot_id'] ?? ''}';
    if (botId.isEmpty) return null;
    final name = '${m['name'] ?? m['display_name'] ?? m['handle'] ?? Brand.name}';
    return Bot(
      id: botId,
      ownerId: '',
      accountId: '${m['id'] ?? ''}',
      name: name.isNotEmpty ? name : Brand.name,
      kind: 'agent',
      vmType: '',
      status: '',
      avatar: '${m['avatar'] ?? ''}',
      imageRef: 'decillion-chat',
    );
  }

  /// Ensures a Direct space exists for [peer] (account id) and returns the
  /// enriched chat summary — used when opening a DM from `dm_threads` that has
  /// no space_id yet (desk / facility / mentionable agents).
  Future<ChatSummary> ensureDirectSpace(ChatSummary chat) async {
    if (!chat.direct) return chat;
    final peer = chat.peer?.id ?? chat.roomId;
    if (peer.isEmpty) return chat;
    final agent = chat.peer?.isAgent ?? false;
    final hasBotId = chat.peer?.botId.isNotEmpty ?? false;
    if (chat.spaceId.isNotEmpty && (!agent || hasBotId)) return chat;
    // The list row knows its pin and who it is; an older node's dm_list may not say.
    final opened = await openDirect(peer);
    final named = (opened.peer?.name ?? '').isNotEmpty || (opened.peer?.handle ?? '').isNotEmpty;
    return opened.copyWith(pinnedAt: opened.pinnedAt ?? chat.pinnedAt, peer: named ? null : chat.peer);
  }

  /// Opens the caller's personal notes chat (Saved Messages / Tooti).
  Future<ChatSummary> openSaved() async {
    final me = session?.accountId ?? '';
    final chat = await openDirect(me);
    return ChatSummary(
      spaceId: chat.spaceId,
      roomId: chat.roomId.isNotEmpty ? chat.roomId : me,
      direct: true,
      spaceName: chat.spaceName,
      spaceAvatar: chat.spaceAvatar,
      roomName: chat.roomName,
      peer: chat.peer ?? ChatPeer(id: me),
      lastBody: chat.lastBody,
      lastSenderId: chat.lastSenderId,
      lastSenderName: chat.lastSenderName,
      lastAttachments: chat.lastAttachments,
      updatedAt: chat.updatedAt,
      unread: chat.unread,
      working: chat.working,
      role: chat.role,
      pinnedAt: chat.pinnedAt,
      saved: true,
      home: true,
      blocked: chat.blocked,
      canSend: chat.canSend,
      typing: chat.typing,
    );
  }

  /// Pins a direct chat (`users.dm_pin` / `users.dm_unpin`). [peer] is the
  /// other account's id.
  Future<void> pinChat(String peer, bool pinned) async {
    await client.call('users', pinned ? 'dm_pin' : 'dm_unpin', body: {'peer': peer});
  }

  /// Pins [chat], whatever kind it is, or takes its pin off.
  Future<void> setPinned(ChatSummary chat, bool pinned) =>
      chat.direct ? pinChat(chat.id, pinned) : pinProject(chat.id, pinned);

  /// Mutes [chat], whatever kind it is, or lets it be heard again.
  Future<void> setMuted(ChatSummary chat, bool muted) =>
      notifyMute(space: chat.direct ? '' : chat.id, peer: chat.direct ? chat.id : '', muted: muted);

  /// Marks [chat], whatever kind it is, read up to the message of [until]; in
  /// a project, [room] is what was read. The others see their messages as seen.
  Future<void> markChatRead(ChatSummary chat, DateTime until, {String room = ''}) =>
      chat.direct ? markDirectRead(chat.id, until) : markSeen(chat.id, until, room: room);

  /// Deletes a direct chat for the caller only (`users.dm_delete`).
  Future<void> clearChat(String peer) async {
    await client.call('users', 'dm_delete', body: {'peer': peer});
  }

  /// Blocks or unblocks a peer (`users.dm_block` / `users.dm_unblock`).
  Future<void> blockDirect(String peer, bool blocked) async {
    await client.call('users', blocked ? 'dm_block' : 'dm_unblock', body: {'peer': peer});
  }

  /// A room's conversation threads: its main thread (the room itself) and
  /// the threads opened in it, most recently active first.
  Future<({RoomThread main, List<RoomThread> threads})> fetchRoomThreads(String spaceId, String roomId) async {
    final resp = await client.call('spaces', 'thread_list', body: {'space': spaceId, 'room': roomId});
    final body = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    final main =
        (body['main'] as Map?)?.cast<String, dynamic>() ?? {'id': body['room'] ?? roomId, 'title': appL10n.main};
    return (
      main: RoomThread.fromJson(main, isMain: true),
      threads: (body['threads'] as List? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((t) => RoomThread.fromJson(t.cast<String, dynamic>()))
          .toList(),
    );
  }

  /// Opens a new thread in a room; it is named after its first message
  /// unless [title] names it.
  Future<RoomThread> createRoomThread(String spaceId, String roomId, {String title = ''}) async {
    final resp = await client.call(
      'spaces',
      'thread_create',
      body: {'space': spaceId, 'room': roomId, if (title.trim().isNotEmpty) 'title': title.trim()},
    );
    final body = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    return RoomThread.fromJson((body['thread'] as Map?)?.cast<String, dynamic>() ?? const {});
  }

  Future<void> renameRoomThread(String threadId, String title) async {
    await client.call('spaces', 'thread_rename', body: {'thread': threadId, 'title': title});
  }

  /// Deletes a thread with its messages (and the agents' context of it).
  Future<void> deleteRoomThread(String threadId) async {
    await client.call('spaces', 'thread_delete', body: {'thread': threadId});
  }

  /// Tells the room's others that the caller is typing (or stopped).
  Future<void> setTyping(String spaceId, String roomId, bool typing) async {
    await client.call('spaces', 'typing_set', body: {'space': spaceId, 'room': roomId, 'typing': typing});
  }

  /// Reports a room message ([messageId]) or a whole room chat to admins
  /// (`spaces.message_report`). For directs use [reportDirect].
  Future<void> reportChat(
    String spaceId,
    String roomId, {
    String messageId = '',
    required String reason,
    String note = '',
  }) async {
    await client.call(
      'spaces',
      'message_report',
      body: {
        'space': spaceId,
        'room': roomId,
        if (messageId.isNotEmpty) 'message': messageId,
        'reason': reason,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  /// Reports a direct message or the whole chat with [peer] (`users.dm_report`).
  Future<void> reportDirect(String peer, {String messageId = '', required String reason, String note = ''}) async {
    await client.call(
      'users',
      'dm_report',
      body: {
        'peer': peer,
        'reason': reason,
        if (messageId.isNotEmpty) 'message_id': messageId,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  /// A room's conversation for a chat page (`spaces.message_list`).
  /// Pass [before] to page further back through history.
  Future<RoomChatPage> fetchRoomChat(String spaceId, String roomId, {int limit = 50, DateTime? before}) async {
    final resp = await readBody(
      'spaces',
      'message_list',
      body: {
        'space': spaceId,
        'room': roomId,
        'limit': limit,
        if (before != null) 'before': before.toUtc().toIso8601String(),
      },
    );
    return RoomChatPage.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// A direct conversation (`users.dm_list`). [peer] is the other account id.
  Future<RoomChatPage> fetchDirectChat(String peer, {int limit = 50, DateTime? before}) async {
    final resp = await readBody(
      'users',
      'dm_list',
      body: {'peer': peer, 'limit': limit, if (before != null) 'before': before.toUtc().toIso8601String()},
    );
    return RoomChatPage.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// Marks a direct conversation read up to [at] (`users.dm_read`).
  Future<void> markDirectRead(String peer, DateTime at) async {
    await client.call('users', 'dm_read', body: {'peer': peer, 'at': at.toUtc().toIso8601String()});
  }

  /// Marks a project read up to [at] (`spaces.seen_set`), and [room] of it: a
  /// room or a thread. Without one nobody learns that their messages were seen.
  Future<void> markSeen(String spaceId, DateTime at, {String room = ''}) async {
    await client.call(
      'spaces',
      'seen_set',
      body: {'space': spaceId, if (room.isNotEmpty) 'room': room, 'at': at.toUtc().toIso8601String()},
    );
  }

  /// Who has read a message the caller wrote (`spaces.message_readers`).
  Future<MessageReaders> fetchMessageReaders(String messageId) async {
    final resp = await client.call('spaces', 'message_readers', body: {'message': messageId});
    return MessageReaders([
      for (final row in (resp.body as Map?)?['readers'] as List? ?? const [])
        if (row is Map)
          if (ChatPeer.fromJson(row.cast<String, dynamic>()) case final who)
            MessageReader(id: who.id, name: who.displayName, avatar: who.avatar),
    ]);
  }

  /// Changes the text of a room message the caller sent.
  Future<void> editRoomMessage(String messageId, String body) async {
    await client.call('spaces', 'message_edit', body: {'message': messageId, 'body': body});
  }

  /// Changes the text of a direct message (`users.dm_edit`).
  Future<void> editDirectMessage(String messageId, String body) async {
    await client.call('users', 'dm_edit', body: {'id': messageId, 'body': body});
  }

  /// Unsend a direct message for both sides (`users.dm_unsend`).
  Future<void> deleteDirectMessage(String messageId) async {
    await client.call('users', 'dm_unsend', body: {'id': messageId});
  }

  /// Signal typing in a direct chat (`users.dm_typing`).
  Future<void> directTyping(String peer) async {
    await client.call('users', 'dm_typing', body: {'peer': peer});
  }

  /// React to a DM (`users.dm_react`); empty [emoji] removes yours.
  Future<void> dmReact(String messageId, {String emoji = ''}) async {
    await client.call('users', 'dm_react', body: {'id': messageId, 'emoji': emoji});
  }

  /// Hide a DM for the caller only (`users.dm_hide`).
  Future<void> dmHide(String messageId) async {
    await client.call('users', 'dm_hide', body: {'id': messageId});
  }

  /// Keep files of a received DM in the caller's storage (`users.dm_keep`).
  Future<void> dmKeep(String messageId, {String file = ''}) async {
    await client.call('users', 'dm_keep', body: {'message': messageId, if (file.isNotEmpty) 'file': file});
  }

  /// Ask the built-in chat assistant to answer a DM that mentioned it
  /// (`users.dm_agent_ask`). [messageId] is the sent message's id.
  Future<void> dmAgentAsk(String messageId) async {
    await client.call('users', 'dm_agent_ask', body: {'message': messageId});
  }

  /// Upload a file to send in a DM (`users.dm_file_upload`); returns file id.
  ///
  /// Pass [voice] with [durationMs] / [waveform] for an in-app voice note so
  /// the node stores Decillion attachment metadata (`voice`, `duration_ms`,
  /// `waveform`) and clients render a voice bubble.
  Future<UploadedFile> dmFileUpload(
    String peer, {
    required String name,
    required String mime,
    required Uint8List bytes,
    bool voice = false,
    int durationMs = 0,
    List<int> waveform = const [],
  }) async {
    final resp = await client.call(
      'users',
      'dm_file_upload',
      body: {
        'to': peer,
        'name': name,
        if (mime.isNotEmpty) 'mime': mime,
        'data': base64Encode(bytes),
        if (voice) 'voice': true,
        if (voice && durationMs > 0) 'duration_ms': durationMs,
        if (voice && waveform.isNotEmpty) 'waveform': waveform,
      },
      requestTimeout: const Duration(minutes: 3),
    );
    final m = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    return fileFrom({
      ...m,
      'id': m['file_id'] ?? m['id'] ?? '',
      'name': m['name'] ?? name,
      'mime': m['mime'] ?? mime,
      'size': m['size'] ?? bytes.length,
      if (voice) 'voice': m['voice'] ?? true,
      if (voice && durationMs > 0) 'duration_ms': m['duration_ms'] ?? durationMs,
      if (voice && waveform.isNotEmpty) 'waveform': m['waveform'] ?? waveform,
    });
  }

  /// Earlier wording of an edited message (plus the current body).
  Future<MessageEditHistory> fetchMessageEdits(String messageId) async {
    final resp = await client.call('spaces', 'message_edits', body: {'message': messageId});
    return MessageEditHistory.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// Deletes a message for everyone: the caller's own, or anyone's for a
  /// project's manager.
  Future<void> deleteRoomMessage(String spaceId, String messageId) async {
    await client.call('spaces', 'message_delete', body: {'space': spaceId, 'message': messageId});
  }

  /// React to a room message; empty [emoji] removes yours.
  Future<Map<String, dynamic>> messageReact(String spaceId, String messageId, {String emoji = ''}) =>
      actionMap('spaces', 'message_react', body: {'space': spaceId, 'message': messageId, 'emoji': emoji});

  /// Hide a room message for the caller only.
  Future<Map<String, dynamic>> messageHide(String spaceId, String messageId) =>
      actionMap('spaces', 'message_hide', body: {'space': spaceId, 'message': messageId});

  /// Keep files of a room message in the caller's storage.
  Future<Map<String, dynamic>> messageKeep(String spaceId, String messageId, {String file = ''}) => actionMap(
    'spaces',
    'message_keep',
    body: {'space': spaceId, 'message': messageId, if (file.isNotEmpty) 'file': file},
  );
}
