import 'account_cache.dart';

/// What of the node's answers the offline cache keeps, and how a conversation's pages are told apart.
///
/// Only reads are cached, and only those named here: an answer that is a live fact (a call's signalling,
/// a typing flag, a wallet balance being spent) or a secret never is. Everything else passes through.
class CachePolicy {
  const CachePolicy();

  /// `namespace.action` of reads cached as one answer per request (stale-while-revalidate: shown at once,
  /// replaced by the next answer, used alone while the node cannot be reached).
  static const docActions = <String>{
    // Chats, rooms, spaces
    'users.dm_threads',
    'users.dm_assistant',
    'spaces.space_list',
    'spaces.space_list_all',
    'spaces.space_get',
    'spaces.space_detail',
    'spaces.space_profile',
    'spaces.room_list',
    'spaces.room_get',
    'spaces.thread_list',
    'spaces.members_list',
    'spaces.pins_get',
    'spaces.bots_list',
    'spaces.tools_list',
    'spaces.widget_list',
    'spaces.desktop_get',
    'spaces.metadata_view',
    'spaces.invitations_list',
    // Files and data of a room or chat
    'spaces.file_list',
    'spaces.file_get',
    'spaces.kv_list',
    'users.storage_files',
    // Agents and the assistant (Buddy brain)
    'bots.bot_list',
    'bots.bot_get',
    'bots.bot_detail',
    'bots.bot_profile',
    'bots.entity_list',
    'bots.entity_get',
    'bots.frontend_get',
    'bots.widget_get',
    'users.brain_rooms',
    'users.brain_memory_get',
    // People
    'users.account_get',
    'users.following_list',
    'users.followers_list',
    'users.notifications_list',
    // Messengers
    'messenger.chats',
    'messenger.platforms',
    'messenger.plugins',
    'messenger.group',
    'messenger.profile',
  };

  /// Reads whose answers are one conversation's messages.
  LogAdapter? logAdapter(String namespace, String action) => switch ('$namespace.$action') {
    'spaces.message_list' => const RoomLogAdapter(),
    'users.dm_list' => const DmLogAdapter(),
    'messenger.history' => const MessengerLogAdapter(),
    _ => null,
  };

  bool isDoc(String namespace, String action) => docActions.contains('$namespace.$action');
  bool handles(String namespace, String action) => isDoc(namespace, action) || logAdapter(namespace, action) != null;
}

/// Turns a message list answer into cache records and back.
abstract class LogAdapter {
  const LogAdapter();

  String chatKey(Map<String, dynamic> body);
  int limitOf(Map<String, dynamic> body) => (body['limit'] as num?)?.toInt() ?? 50;

  /// Null for the newest page.
  bool isNewest(Map<String, dynamic> body);

  /// The time the request pages back from (an older page), given what the cache knows.
  int? anchorOf(Map<String, dynamic> body, Map<String, dynamic> extra);

  List<LogEntry> entries(Map<String, dynamic> resp);
  bool hasMore(Map<String, dynamic> resp);

  /// The non-message fields to remember with the conversation.
  Map<String, dynamic> extraOf(Map<String, dynamic> resp, List<LogEntry> page) {
    return {
      for (final e in resp.entries)
        if (e.key != 'messages') e.key: e.value,
    };
  }

  /// An answer made from the cache.
  Map<String, dynamic> compose(LogRead read);

  /// A live event's message as a record, or null when it is not one.
  LogEntry? entryOf(Object? message);

  static int? _ms(Object? v) {
    if (v is num) return v.toInt();
    final t = DateTime.tryParse('$v');
    return t?.millisecondsSinceEpoch;
  }
}

/// `spaces.message_list` (a room's messages).
class RoomLogAdapter extends LogAdapter {
  const RoomLogAdapter();

  /// Chat keys: `r:<space>:<room>`.
  static String keyOf(Object? space, Object? room) => 'r:$space:$room';

  @override
  String chatKey(Map<String, dynamic> body) => keyOf(body['space'], body['room']);
  @override
  bool isNewest(Map<String, dynamic> body) => body['before'] == null;
  @override
  int? anchorOf(Map<String, dynamic> body, Map<String, dynamic> extra) => LogAdapter._ms(body['before']);

  @override
  List<LogEntry> entries(Map<String, dynamic> resp) {
    final out = <LogEntry>[];
    for (final m in resp['messages'] as List? ?? const []) {
      final e = entryOf(m);
      if (e != null) out.add(e);
    }
    return out;
  }

  @override
  LogEntry? entryOf(Object? m) {
    if (m is! Map) return null;
    final id = '${m['id'] ?? ''}';
    final ts = LogAdapter._ms(m['created_at'] ?? m['sent_at']);
    if (id.isEmpty || ts == null) return null;
    return LogEntry(id, ts, m.cast<String, dynamic>());
  }

  @override
  bool hasMore(Map<String, dynamic> resp) => resp['has_more'] == true;

  /// What was true at the last read is not true any more: who is typing, which agent is working.
  static const _volatile = {
    'typing',
    'peer_typing',
    'working',
    'working_detail',
    'agents_working',
    'messages',
    'has_more',
  };

  @override
  Map<String, dynamic> extraOf(Map<String, dynamic> resp, List<LogEntry> page) => {
    for (final e in resp.entries)
      if (!_volatile.contains(e.key)) e.key: e.value,
  };

  @override
  Map<String, dynamic> compose(LogRead read) => {
    ...read.extra,
    'messages': [for (final e in read.entries) e.json],
    'has_more': read.hasMore,
  };
}

/// `users.dm_list` (a direct conversation, an agent's or the assistant's included).
class DmLogAdapter extends RoomLogAdapter {
  const DmLogAdapter();
  static String dmKey(Object? peer) => 'd:$peer';
  @override
  String chatKey(Map<String, dynamic> body) => dmKey(body['peer']);
}

/// `messenger.history` (a bridged chat: pages are asked for by the opaque token the last answer gave).
class MessengerLogAdapter extends LogAdapter {
  const MessengerLogAdapter();
  static String keyOf(Object? chat) => 'm:$chat';
  static const _tokenPrefix = 'a:';

  @override
  String chatKey(Map<String, dynamic> body) => keyOf(body['chat']);
  @override
  int limitOf(Map<String, dynamic> body) => (body['limit'] as num?)?.toInt() ?? 40;
  @override
  bool isNewest(Map<String, dynamic> body) => '${body['before'] ?? ''}'.isEmpty;

  /// A token means "older than the oldest message of the page that gave it": remembered when it was given.
  @override
  int? anchorOf(Map<String, dynamic> body, Map<String, dynamic> extra) =>
      (extra['$_tokenPrefix${body['before']}'] as num?)?.toInt();

  @override
  List<LogEntry> entries(Map<String, dynamic> resp) {
    final out = <LogEntry>[];
    for (final m in resp['messages'] as List? ?? const []) {
      final e = entryOf(m);
      if (e != null) out.add(e);
    }
    return out;
  }

  @override
  LogEntry? entryOf(Object? m) {
    if (m is! Map) return null;
    final id = '${m['id'] ?? ''}';
    final ts = LogAdapter._ms(m['ts']);
    if (id.isEmpty || ts == null) return null;
    return LogEntry(id, ts, m.cast<String, dynamic>());
  }

  @override
  bool hasMore(Map<String, dynamic> resp) => '${resp['next'] ?? ''}'.isNotEmpty;

  @override
  Map<String, dynamic> extraOf(Map<String, dynamic> resp, List<LogEntry> page) {
    final next = '${resp['next'] ?? ''}';
    if (next.isEmpty || page.isEmpty) return const {};
    return {'$_tokenPrefix$next': page.map((e) => e.ts).reduce((a, b) => a < b ? a : b)};
  }

  @override
  Map<String, dynamic> compose(LogRead read) {
    // The token that continues past the oldest message served, if this cache ever was given one.
    var next = '';
    if (read.hasMore && read.entries.isNotEmpty) {
      final oldest = read.entries.first.ts;
      for (final e in read.extra.entries) {
        if (e.key.startsWith(_tokenPrefix) && e.value == oldest) next = e.key.substring(_tokenPrefix.length);
      }
    }
    return {
      'messages': [for (final e in read.entries) e.json],
      'next': next,
    };
  }
}
