import 'dart:async';

import '../../../core/platform/platform_mode.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/profile.dart';
import '../buddy_service.dart';
import 'buddy_api.dart';

/// The person: profile, wallet, preferences and what they follow.
mixin AccountsApi on BuddyApi {
  Future<Wallet> fetchWallet() async {
    final resp = await client.call('finance', 'wallet_get');
    return Wallet.fromJson(resp.body as Map<String, dynamic>);
  }

  /// Claim demo credits from the rate-limited faucet.
  Future<int> claimFaucet() async {
    final resp = await client.call('finance', 'faucet');
    return ((resp.body as Map?)?['amount'] as num?)?.toInt() ?? 0;
  }

  /// How the node takes new people and signs them in (`auth.config`).
  Future<AuthConfig> authConfig() async => AuthConfig.fromJson(
      await actionMap('auth', 'config', anonymous: true));

  /// Emails a one-time code that verifies [email]; returns how the node
  /// delivers it (`email`, or `log` on a node without mail).
  Future<String> sendVerification(String email) async {
    final out = await actionMap('auth', 'send_verification',
        body: {'email': email, ...PlatformMode.authField}, anonymous: true);
    return '${out['delivery'] ?? ''}';
  }

  /// Ledger entries (ordered newest first).
  Future<List<Map<String, dynamic>>> fetchLedger(
      {int limit = 50, int offset = 0}) async {
    final resp = await client.call('finance', 'ledger_list', body: {
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['entries'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<AccountSummary> fetchAccount(String id) async {
    final resp =
        await client.call('users', 'account_get', body: {'account': id});
    return AccountSummary.fromJson(resp.body as Map<String, dynamic>);
  }

  /// List files uploaded to a space/room.
  Future<List<Map<String, dynamic>>> fetchFiles(String spaceId,
      {String? roomId, int limit = 100, int offset = 0}) async {
    final resp = await client.call('spaces', 'file_list', body: {
      'space': spaceId,
      if (roomId != null && roomId.isNotEmpty) 'room': roomId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['files'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// Search people (never agents or apps) by handle/email.
  ///
  /// `users.search` matches every account, so the people-only contract is
  /// enforced here: the request asks for `kind: user` and the result is
  /// filtered again in case the backend ignores it.
  Future<List<AccountSummary>> searchUsers(String query,
      {int limit = 20, int offset = 0}) async {
    final resp = await client.call('users', 'search', body: {
      'query': query,
      'kind': 'user',
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['users'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AccountSummary.fromJson)
        .where((u) => u.kind == 'user')
        .toList();
  }

  /// Rich user/account profile (metadata, follow counts, relationship).
  Future<UserProfile> fetchUserProfile(String accountId) async {
    final resp =
        await client.call('users', 'account_get', body: {'account': accountId});
    return UserProfile.fromJson(resp.body as Map<String, dynamic>);
  }

  /// Follow an account.
  Future<void> followUser(String accountId) async {
    await client.call('users', 'follow', body: {'account': accountId});
  }

  /// Unfollow an account.
  Future<void> unfollowUser(String accountId) async {
    await client.call('users', 'unfollow', body: {'account': accountId});
  }

  /// Accounts an account follows.
  Future<List<AccountSummary>> fetchFollowing(
      {String? accountId, int limit = 50, int offset = 0}) async {
    final resp = await client.call('users', 'following_list', body: {
      if (accountId != null && accountId.isNotEmpty) 'account': accountId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['users'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AccountSummary.fromJson)
        .toList();
  }

  /// Accounts following an account.
  Future<List<AccountSummary>> fetchFollowers(
      {String? accountId, int limit = 50, int offset = 0}) async {
    final resp = await client.call('users', 'followers_list', body: {
      if (accountId != null && accountId.isNotEmpty) 'account': accountId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['users'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AccountSummary.fromJson)
        .toList();
  }

  /// Rich agent or app profile (description, resources, usage, entities,
  /// marketplace listing).
  Future<BotProfile> fetchBotProfile(String botId) async {
    final resp = await client.call('bots', 'bot_profile', body: {'bot': botId});
    return BotProfile.fromJson(resp.body as Map<String, dynamic>);
  }

  /// Rich workspace profile (members, rooms, agents, posts, files).
  Future<SpaceProfile> fetchSpaceProfile(String spaceId) async {
    final resp =
        await client.call('spaces', 'space_profile', body: {'space': spaceId});
    return SpaceProfile.fromJson(resp.body as Map<String, dynamic>);
  }

  /// Rolled-up LLM token usage of a space, grouped per room and per agent
  /// (`usage.summary`).
  Future<Map<String, dynamic>> fetchUsageSummary(String spaceId,
      {int limit = 200}) async {
    final resp = await client.call('usage', 'summary', body: {
      'space': spaceId,
      'limit': limit,
    });
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Raw LLM token usage events of a space, optionally filtered by room/bot
  /// (`usage.list`), newest first.
  Future<List<Map<String, dynamic>>> fetchUsageList(String spaceId,
      {String roomId = '',
      String botId = '',
      int limit = 50,
      int offset = 0}) async {
    final resp = await client.call('usage', 'list', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
      if (botId.isNotEmpty) 'bot': botId,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['usages'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// Room details (`spaces.room_get` — Expo has no `room_profile`).
  Future<RoomProfile> fetchRoomProfile(String roomId) async {
    final resp =
        await client.call('spaces', 'room_get', body: {'room': roomId});
    final m = (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
    return RoomProfile.fromJson({
      'id': m['id'] ?? roomId,
      'name': m['name'] ?? '',
      'topic': m['topic'] ?? '',
      'space_id': m['space_id'] ?? '',
      'space_name': m['space_name'] ?? '',
      'member_count': m['member_count'] ?? 0,
      'agent_count': m['agent_count'] ?? 0,
      'message_count': m['message_count'] ?? 0,
      'file_count': m['file_count'] ?? 0,
      'am_member': m['am_member'] ?? false,
      'recent_messages': m['recent_messages'] ?? const <dynamic>[],
    });
  }

  /// Join a public workspace (or accept a pending invitation).
  Future<void> joinSpace(String spaceId) async {
    await client.call('spaces', 'join', body: {'space': spaceId});
  }

  /// Load the signed-in user's metadata tree (for preferences/profile edits).
  Future<Map<String, dynamic>> fetchMyMetadata() async {
    final me = session?.accountId ?? '';
    if (me.isEmpty) return const {};
    final resp =
        await client.call('users', 'metadata_view', body: {'account': me});
    final m = resp.body as Map<String, dynamic>;
    final tree = m['tree'];
    return tree is Map<String, dynamic> ? tree : const {};
  }

  /// Apply a JSON patch to the signed-in user's metadata.
  Future<void> updateMetadata(List<Map<String, dynamic>> patch) async {
    await client.call('users', 'metadata_patch', body: {'patch': patch});
  }

  Future<Map<String, dynamic>> privacyGet() =>
      actionMap('users', 'privacy_get');

  Future<Map<String, dynamic>> privacySet(Map<String, dynamic> prefs) =>
      actionMap('users', 'privacy_set', body: prefs);

  Future<Map<String, dynamic>> notifyPrefs() =>
      actionMap('users', 'notify_prefs');

  Future<Map<String, dynamic>> notifySet(
          {required String category, required bool enabled}) =>
      actionMap('users', 'notify_set',
          body: {'category': category, 'enabled': enabled});

  /// Mute a room or personal chat (`users.notify_mute`: kind, id, muted).
  Future<Map<String, dynamic>> notifyMute({
    String space = '',
    String peer = '',
    required bool muted,
  }) {
    final kind = space.isNotEmpty ? 'space' : 'peer';
    final id = space.isNotEmpty ? space : peer;
    return actionMap('users', 'notify_mute',
        body: {'kind': kind, 'id': id, 'muted': muted});
  }

  Future<Map<String, dynamic>> creditRequest({
    required String reason,
    double amountUsd = 0,
  }) =>
      actionMap('finance', 'credit_request', body: {
        'reason': reason,
        if (amountUsd > 0) 'amount_usd': amountUsd,
      });

  Future<Map<String, dynamic>> creditRequestsMine() =>
      actionMap('finance', 'credit_requests_mine');

  Future<Map<String, dynamic>> adminAILog(
          {Map<String, dynamic> body = const {}}) =>
      actionMap('users', 'admin_ai_log', body: body);

  Future<Map<String, dynamic>> emailTemplates() =>
      actionMap('settings', 'email_templates');

  Future<Map<String, dynamic>> emailPreview(String key) =>
      actionMap('settings', 'email_preview', body: {'key': key});
}
