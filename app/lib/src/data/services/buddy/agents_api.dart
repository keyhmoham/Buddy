import 'dart:async';

import '../../../domain/models/bot.dart';
import '../../../domain/models/room_message.dart';
import '../../../domain/models/room_work.dart';
import 'buddy_api.dart';
import 'files_api.dart';

/// Agents and apps, their work and what they store.
mixin AgentsApi on BuddyApi, FilesApi {
  /// The project's agent work (newest first): runs live and queued now, and
  /// each run's history. Every room's; callers keep their own.
  Future<({List<WorkRun> live, List<WorkRun> queued, List<WorkEntry> entries})>
      roomWork(String spaceId, {int limit = 40}) async {
    final resp = await client
        .call('spaces', 'turn_log', body: {'space': spaceId, 'limit': limit});
    final body = (resp.body as Map?) ?? const {};
    List<Map<String, dynamic>> rows(String key) => [
          for (final r in (body[key] as List? ?? const []))
            if (r is Map) Map<String, dynamic>.from(r)
        ];
    return (
      live: rows('live').map(WorkRun.fromJson).toList(),
      queued: rows('queued').map(WorkRun.fromJson).toList(),
      entries: rows('entries').map(WorkEntry.fromJson).toList(),
    );
  }

  /// What the room's agents are doing now and the answers they are writing.
  /// Pass the last [seq] to wait (up to about 20 s) for the next change.
  Future<({int seq, List<LiveActivity> activity})> roomLive(
      String spaceId, String roomId,
      {int seq = 0}) async {
    final resp = await client.call('spaces', 'live',
        body: {'space': spaceId, 'room': roomId, if (seq > 0) 'seq': seq},
        requestTimeout: const Duration(seconds: 40));
    final body = (resp.body as Map?) ?? const {};
    return (
      seq: (body['seq'] as num?)?.toInt() ?? 0,
      activity: [
        for (final a in (body['activity'] as List? ?? const []))
          if (a is Map) LiveActivity.fromJson(Map<String, dynamic>.from(a))
      ],
    );
  }

  /// Stops a queued or running turn.
  Future<void> cancelTurn(String turnId) async {
    await client.call('spaces', 'turn_cancel', body: {'turn': turnId});
  }

  /// Runs an interrupted turn again, as it was.
  Future<void> resumeTurn(String turnId) async {
    await client.call('spaces', 'turn_resume',
        body: {'turn': turnId, 'verdict': 'not_executed'});
  }

  /// The questions the project's agents are waiting on people for.
  Future<List<AgentQuestion>> agentQuestions(String spaceId) async {
    final resp = await client
        .call('spaces', 'agent_questions', body: {'space': spaceId});
    return [
      for (final q in ((resp.body as Map?)?['questions'] as List? ?? const []))
        if (q is Map) AgentQuestion.fromJson(Map<String, dynamic>.from(q))
    ];
  }

  /// Answers an agent's question; the agent carries on with it.
  Future<void> answerAgent(
      String spaceId, AgentQuestion question, String answer) async {
    await client.call('spaces', 'agent_answer',
        body: {
          'space': spaceId,
          'room': question.roomId,
          'bot': question.botId,
          'question_id': question.id,
          'answer': answer,
        },
        requestTimeout: const Duration(minutes: 10));
  }

  Future<RoomMessage> sendRoomMessage(
      String spaceId, String roomId, String body,
      {List<String> mentions = const [],
      List<String> attachments = const [],
      String replyTo = ''}) async {
    // Expo: mentions go through turn_submit (no reply_to); plain sends use
    // message_send (reply_to allowed). Do not host-rewrite the body first —
    // Expo posts/messages send the body as written.
    final resp = mentions.isNotEmpty
        ? await client.call('spaces', 'turn_submit', body: {
            'space': spaceId,
            'room': roomId,
            'submission_id':
                '${session?.accountId ?? 'client'}:${DateTime.now().microsecondsSinceEpoch}',
            'body': body,
            'prompt': body,
            'seeds': mentions,
            if (attachments.isNotEmpty) 'attachments': attachments,
          })
        : await client.call('spaces', 'message_send', body: {
            'space': spaceId,
            'room': roomId,
            'body': body,
            // Mentions travel even when empty is intentional: Direct rooms
            // apply spaces.directMentions (founding peer agent) server-side.
            if (attachments.isNotEmpty) 'attachments': attachments,
            if (replyTo.isNotEmpty) 'reply_to': replyTo,
          });
    final m = resp.body as Map<String, dynamic>;
    return RoomMessage(
      id: m['message_id'] as String? ?? m['id'] as String? ?? '',
      spaceId: spaceId,
      roomId: roomId,
      senderId: session?.accountId ?? '',
      body: body,
      createdAt: DateTime.now(),
      mentions: mentions,
      attachments: await resolveAttachments(attachments),
      replyTo: replyTo,
    );
  }

  /// Sends a direct message (`users.dm_send`).
  ///
  /// [voice] marks what a person said aloud in a live voice chat: the node
  /// answers it at once and briefly, as someone waits to hear it.
  Future<RoomMessage> sendDirectMessage(
    String peer,
    String body, {
    List<String> attachments = const [],
    String replyTo = '',
    bool voice = false,
  }) async {
    final resp = await client.call('users', 'dm_send', body: {
      'to': peer,
      'body': body,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (attachments.isNotEmpty) 'attachments': attachments,
      if (voice) 'voice': true,
    });
    final m = resp.body as Map<String, dynamic>;
    return RoomMessage(
      id: m['id'] as String? ?? '',
      spaceId: '',
      roomId: peer,
      senderId: session?.accountId ?? '',
      body: body,
      createdAt: DateTime.now(),
      attachments: await resolveAttachments(attachments),
      replyTo: replyTo,
    );
  }

  Future<List<Bot>> fetchBots({int limit = 100, int offset = 0}) async {
    final resp = await readBody('bots', 'bot_list', body: {
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['bots'] as List? ?? [];
    // Sandboxes are computers, not apps — never surface them in bot lists.
    return list
        .whereType<Map<String, dynamic>>()
        .map(Bot.fromJson)
        .where((b) => !b.isSandbox)
        .toList();
  }

  /// List the bots (agents and apps) installed in a space. Bots are only
  /// present here when explicitly added through [addBotToSpace]. The space
  /// sandbox is omitted: it is a computer, not an app.
  Future<List<Bot>> fetchSpaceBots(String spaceId) async {
    final resp =
        await client.call('spaces', 'bots_list', body: {'space': spaceId});
    final list = (resp.body as Map?)?['bots'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map((j) => Bot.fromJson({
              'id': j['id'],
              'owner_id': j['owner_id'] ?? '',
              'account_id': j['account_id'],
              'name': j['name'],
              'kind': j['kind'],
              'vm_type': j['vm_type'],
              'status': j['status'],
              'image_ref': j['image_ref'] ?? '',
              'has_frontend': j['has_frontend'] ?? false,
              'avatar': j['avatar'] ?? '',
            }))
        .where((b) => !b.isSandbox)
        .toList();
  }

  /// Add a bot (agent or app) to a space so it becomes available there.
  Future<void> addBotToSpace(String spaceId, String botId,
      {String roomId = ''}) async {
    await client.call('spaces', 'bot_add', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
      'bot': botId,
    });
  }

  /// Remove a bot from a space.
  Future<void> removeBotFromSpace(String spaceId, String botId,
      {String roomId = ''}) async {
    await client.call('spaces', 'bot_remove', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
      'bot': botId,
    });
  }

  Future<Bot> createBot({
    required String name,
    required String kind,
    required String vmType,
    String? description,
    String? imageRef,
    String? specYml,
    String? frontend,
    String? module,
    String? instructions,
    String? provider,
    String? model,
    int? maxTurns,
    int? maxTokens,
    List<Map<String, dynamic>>? skills,
    String? widgetDsl,
    int? cpu,
    int? memoryMb,
    int? diskMb,
    Map<String, String>? entities,
  }) async {
    final resp = await client.call('bots', 'bot_create', body: {
      'name': name,
      'kind': kind,
      'vm_type': vmType,
      if (description != null && description.isNotEmpty)
        'description': description,
      if (imageRef != null && imageRef.isNotEmpty) 'image_ref': imageRef,
      if (specYml != null && specYml.isNotEmpty) 'spec_yml': specYml,
      if (frontend != null && frontend.isNotEmpty) 'frontend': frontend,
      if (module != null && module.isNotEmpty) 'module': module,
      if (instructions != null && instructions.isNotEmpty)
        'instructions': instructions,
      if (provider != null && provider.isNotEmpty) 'provider': provider,
      if (model != null && model.isNotEmpty) 'model': model,
      if (maxTurns != null && maxTurns > 0) 'max_turns': maxTurns,
      if (maxTokens != null && maxTokens > 0) 'max_tokens': maxTokens,
      if (skills != null && skills.isNotEmpty) 'skills': skills,
      if (widgetDsl != null && widgetDsl.isNotEmpty) 'widget_dsl': widgetDsl,
      if (cpu != null && cpu > 0)
        'resources': {
          'cpu': cpu,
          'memory': memoryMb ?? 512,
          'disk': diskMb ?? 512,
        },
      if (entities != null && entities.isNotEmpty) 'entities': entities,
    });
    final m = resp.body as Map<String, dynamic>;
    return Bot(
      id: m['bot_id'] as String? ?? '',
      ownerId: session?.accountId ?? '',
      accountId: '',
      name: name,
      kind: kind,
      vmType: vmType,
      status: m['status'] as String? ?? 'pending',
    );
  }

  Future<void> botLifecycle(String botId, String op) async {
    await client.call('bots', 'bot_lifecycle', body: {'bot': botId, 'op': op});
  }

  /// A bot's descriptor and, for its owner, its configuration (an agent's
  /// form fields under `agent`), as bots.bot_detail reports it.
  Future<Map<String, dynamic>> fetchBotDetail(String botId) async {
    final resp = await client.call('bots', 'bot_detail', body: {'bot': botId});
    return (resp.body as Map?)?.cast<String, dynamic>() ?? {};
  }

  /// Changes an existing bot; only what is given changes. An agent whose
  /// configuration or computer changes is redeployed with it.
  ///
  /// Decillion's `bots.bot_edit` takes name/instructions/provider/model and
  /// `descriptor_patch` (description, avatar, …). VM size changes go through
  /// `bots.bot_resize`. Create-time fields (`max_turns`, `skills`, …) are not
  /// editable on this action.
  Future<void> editBot(
    String botId, {
    String? name,
    String? description,
    String? instructions,
    String? provider,
    String? model,
    int? maxTurns,
    int? maxTokens,
    List<Map<String, dynamic>>? skills,
    int? cpu,
    int? memoryMb,
    int? diskMb,
  }) async {
    // maxTurns / maxTokens / skills are create-time YAML on Decillion and are
    // not accepted by bot_edit; kept on the signature for the agent form.
    final _ = (maxTurns, maxTokens, skills);
    final descriptorPatch = <String, dynamic>{
      if (description != null) 'description': description,
      if (name != null) 'name': name,
      if (provider != null && provider.isNotEmpty) 'provider': provider,
      if (model != null && model.isNotEmpty) 'model': model,
    };
    await client.call('bots', 'bot_edit', body: {
      'bot': botId,
      if (name != null) 'name': name,
      if (instructions != null) 'instructions': instructions,
      if (provider != null && provider.isNotEmpty) 'provider': provider,
      if (model != null && model.isNotEmpty) 'model': model,
      if (descriptorPatch.isNotEmpty) 'descriptor_patch': descriptorPatch,
    });
    if (cpu != null && cpu > 0) {
      await client.call('bots', 'bot_resize', body: {
        'bot': botId,
        'cpu': cpu,
        'memory_mb': memoryMb ?? 512,
        'disk_mb': diskMb ?? 512,
      });
    }
  }

  Future<Bot> fetchBot(String botId) async {
    final resp = await client.call('bots', 'bot_get', body: {'bot': botId});
    return Bot.fromJson(resp.body as Map<String, dynamic>);
  }

  /// Chat with an agent or ask an app backend (`message.ask`: to, body, …).
  Future<String> askBot(String botId, String message,
      {List<Map<String, String>> history = const []}) async {
    final resp = await client.call('message', 'ask', body: {
      'to': botId,
      'body': message,
    }, requestTimeout: const Duration(minutes: 5));
    final m = resp.body as Map<String, dynamic>;
    if (m['status'] == 'answered' && m['response'] != null) {
      return (m['response'] as String?) ?? '';
    }
    final correlation = m['correlation_id'] as String? ?? '';
    if (correlation.isEmpty) return '';
    // Poll once for the answer.
    final got =
        await client.call('message', 'get', body: {'message': correlation});
    final g = got.body as Map<String, dynamic>;
    return (g['response'] as String?) ?? '';
  }

  /// Ask a bot inside a space (`spaces.ask`: space, bot, body, room?,
  /// attachments?). Client timeout matches Expo (5 minutes).
  Future<String> askBotInSpace(String spaceId, String botId, String message,
      {List<Map<String, String>> history = const [], String roomId = ''}) async {
    final resp = await client.call('spaces', 'ask', body: {
      'space': spaceId,
      'bot': botId,
      'body': message,
      if (roomId.isNotEmpty) 'room': roomId,
    }, requestTimeout: const Duration(minutes: 5));
    final m = resp.body as Map<String, dynamic>;
    return (m['reply'] as String?) ?? '';
  }

  /// Run a shell command in a space's shared sandbox.
  Future<String> sandboxExec(String spaceId, String command) async {
    final resp = await client.call('spaces', 'sandbox_exec', body: {
      'space': spaceId,
      'command': command,
    });
    return ((resp.body as Map?)?['output'] as String?) ?? '';
  }

  /// Workspace computer status (`spaces.computer` operation `status`).
  Future<Map<String, dynamic>> sandboxStatus(String spaceId) async {
    final resp = await client.call('spaces', 'computer', body: {
      'space': spaceId,
      'operation': 'status',
    }, requestTimeout: const Duration(minutes: 3));
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Provision / wake the workspace computer (`spaces.computer` `provision`).
  Future<Map<String, dynamic>> sandboxStart(String spaceId) async {
    final resp = await client.call('spaces', 'computer', body: {
      'space': spaceId,
      'operation': 'provision',
    }, requestTimeout: const Duration(minutes: 3));
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Sleep the workspace computer (`spaces.computer` `sleep`).
  Future<Map<String, dynamic>> sandboxStop(String spaceId) async {
    final resp = await client.call('spaces', 'computer', body: {
      'space': spaceId,
      'operation': 'sleep',
    }, requestTimeout: const Duration(minutes: 3));
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Search public workspaces across the platform (paged).
  Future<List<Map<String, dynamic>>> searchSpaces(String query,
      {int limit = 20, int offset = 0}) async {
    final resp = await client.call('spaces', 'space_search', body: {
      if (query.isNotEmpty) 'query': query,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['spaces'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// List the apps available to agents in a space (sandbox is sandbox_exec).
  Future<List<Map<String, dynamic>>> fetchSpaceTools(String spaceId,
      {String? roomId}) async {
    final resp = await client.call('spaces', 'tools_list', body: {
      'space': spaceId,
      if (roomId != null && roomId.isNotEmpty) 'room': roomId,
    });
    final list = (resp.body as Map?)?['tools'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// Search agents and apps across the whole platform (paged). Sandbox
  /// instances are never returned as apps.
  Future<List<Map<String, dynamic>>> searchBots(String query,
      {String kind = '', int limit = 20, int offset = 0}) async {
    final resp = await client.call('bots', 'bot_search', body: {
      if (query.isNotEmpty) 'query': query,
      if (kind.isNotEmpty) 'kind': kind,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['bots'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .where((b) => !Bot.fromJson({
              'id': b['id'],
              'owner_id': b['owner_id'] ?? '',
              'account_id': b['account_id'] ?? '',
              'name': b['name'],
              'kind': b['kind'],
              'vm_type': b['vm_type'],
              'status': b['status'] ?? '',
            }).isSandbox)
        .toList();
  }

  /// Members of a space (`spaces.members_list`: space, limit, offset). [kind]
  /// is filtered client-side (Expo does not send it).
  Future<List<Map<String, dynamic>>> fetchSpaceMembers(String spaceId,
      {String kind = '', int limit = 50, int offset = 0}) async {
    final resp = await client.call('spaces', 'members_list', body: {
      'space': spaceId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    var list = (resp.body as Map?)?['members'] as List? ?? [];
    var members = list.whereType<Map<String, dynamic>>().toList();
    if (kind.isNotEmpty) {
      members = [
        for (final m in members)
          if ('${m['kind'] ?? ''}' == kind) m
      ];
    }
    return members;
  }

  /// Search room messages across a whole space, newest first (paged).
  Future<List<Map<String, dynamic>>> searchSpaceMessages(String spaceId,
      {String query = '', int limit = 50, int offset = 0}) async {
    final resp = await client.call('spaces', 'message_search', body: {
      'space': spaceId,
      if (query.isNotEmpty) 'query': query,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['messages'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// Store a runtime entity (backend, spec, frontend, static file, ...) for a
  /// bot under a contract key. Keys are set at runtime — new entity types need
  /// no schema or code changes. Pass [base64] = true for binary content.
  Future<void> putBotEntity(String botId, String key, String value,
      {String mime = '', bool base64 = false}) async {
    await client.call('bots', 'entity_put', body: {
      'bot': botId,
      'key': key,
      'value': value,
      if (mime.isNotEmpty) 'mime': mime,
      if (base64) 'encoding': 'base64',
    });
  }

  /// Read a runtime entity of a bot. Text entities return the raw text;
  /// binary entities return base64 (check [fetchBotEntityInfo]).
  Future<String> fetchBotEntity(String botId, String key) async {
    final info = await fetchBotEntityInfo(botId, key);
    return info['value'] as String? ?? '';
  }

  /// Read a runtime entity with its metadata (value, mime, size, encoding).
  Future<Map<String, dynamic>> fetchBotEntityInfo(
      String botId, String key) async {
    final resp = await client.call('bots', 'entity_get', body: {
      'bot': botId,
      'key': key,
    });
    final m = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    return {
      'value': m['value'] as String? ?? '',
      'mime': m['mime'] as String? ?? '',
      'size': (m['size'] as num?)?.toInt() ?? 0,
      'encoding': m['encoding'] as String? ?? 'text',
    };
  }

  /// List the runtime entity keys stored for a bot.
  Future<List<String>> listBotEntities(String botId) async {
    final resp = await client.call('bots', 'entity_list', body: {'bot': botId});
    final list = (resp.body as Map?)?['entities'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map((e) => e['key'] as String? ?? '')
        .where((k) => k.isNotEmpty)
        .toList();
  }

  /// Delete a runtime entity of a bot.
  Future<void> deleteBotEntity(String botId, String key) async {
    await client
        .call('bots', 'entity_delete', body: {'bot': botId, 'key': key});
  }
}
