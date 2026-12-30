import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/brand/brand.dart';
import '../../core/l10n/l10n.dart';
import '../../core/live/live_connection.dart';
import '../../core/live/live_event.dart';
import '../../core/live/live_reader.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_message.dart';
import '../services/tooti_service.dart';

/// Asking the person's agents about a messenger chat.
///
/// Everything here is kept by Decillion (a thread per chat in the person's own
/// workspace) and shown by this app next to the chat. Nothing is ever written
/// to the chat's network: the only way a message reaches it is the gateway's
/// `send`, which a person uses on purpose.

/// An agent the person may ask.
class AgentChoice {
  const AgentChoice({required this.id, required this.name, required this.kind});
  final String id;
  final String name;

  /// `brain` (their own Decillion) or `agent`.
  final String kind;
}

/// One thing the person asked and what came of it.
class AgentExchange {
  AgentExchange({
    required this.runId,
    required this.instruction,
    required this.startedAt,
    this.status = 'queued',
    this.reply = '',
    this.error = '',
    this.questionId = '',
    this.question = '',
    this.options = const [],
    this.agentName = '',
    this.about = '',
    this.agentId = 'brain',
    this.computer = true,
    this.files = const [],
  });

  final String runId;
  final String instruction;
  final DateTime startedAt;
  String status;
  String reply;
  String error;
  String questionId;
  String question;
  List<String> options;
  String agentName;

  /// What it was about ("the last 40 messages", "1 message").
  String about;

  /// Who was asked and whether it may use the person's computer: a follow-up asks the same.
  final String agentId;
  final bool computer;

  /// The ids of the files the agent made in the person's workspace during this run.
  List<String> files;

  bool get finished => const {'done', 'failed', 'cancelled', 'blocked'}.contains(status);
  bool get waitingForPerson => status == 'needs_input' && questionId.isNotEmpty;
  bool get working => !finished && !waitingForPerson;
}

/// A conversation as the node keeps it: what was said, and the workspace and room it lives in (the
/// person's own hidden workspace), which an app needs to show that room's desk. The ids are empty
/// from a node that does not say.
class AgentThread {
  const AgentThread({this.lines = const [], this.spaceId = '', this.roomId = ''});
  final List<({String role, String text, DateTime at})> lines;
  final String spaceId;
  final String roomId;
}

abstract class AgentApi {
  Future<List<AgentChoice>> agents();
  Future<({String runId, String status, String agentName})> start({
    required String agent,
    required String instruction,
    required String threadKey,
    required Map<String, dynamic> context,
    bool computer = true,
    bool memory = true,
    String submission = '',
  });
  Future<Map<String, dynamic>> run(String runId);
  Future<void> cancel(String runId);
  Future<void> answer(String runId, String questionId, String answer);
  Future<List<({String role, String text, DateTime at})>> thread(String key);

  /// The conversation with where it lives. Where the node says nothing of that, just its lines.
  Future<AgentThread> readThread(String key) async => AgentThread(lines: await thread(key));
  Future<void> clear(String key);

  /// The room of the person's agents for a chat of a messenger, made when it is not there yet (the node's `messenger.agent_open`):
  /// its ids open the chat's desk and whiteboard before anything was ever asked. Null where the node cannot say.
  Future<({String spaceId, String roomId})?> openRoom(String chatId) async => null;
}

/// The Decillion node's side, through the signed `spaces.service_*` actions.
class DecillionAgentApi implements AgentApi {
  DecillionAgentApi(this.service);
  final TootiService service;

  @override
  Future<List<AgentChoice>> agents() async {
    final j = await service.actionMap('spaces', 'service_agents');
    return [
      for (final a in (j['agents'] as List? ?? const []))
        if (a is Map) AgentChoice(id: '${a['id']}', name: '${a['name']}', kind: '${a['kind']}'),
    ];
  }

  @override
  Future<({String runId, String status, String agentName})> start({
    required String agent,
    required String instruction,
    required String threadKey,
    required Map<String, dynamic> context,
    bool computer = true,
    bool memory = true,
    String submission = '',
  }) async {
    final j = await service.actionMap(
      'spaces',
      'service_run',
      body: {
        'agent': agent,
        'instruction': instruction,
        'thread_key': threadKey,
        'context': context,
        'computer': computer,
        'memory': memory,
        // A run from a chat never sends: what it writes is only ever a draft.
        'outbound': false,
        if (submission.isNotEmpty) 'submission': submission,
      },
    );
    final who = j['agent'] is Map ? '${(j['agent'] as Map)['name']}' : '';
    return (runId: '${j['run_id']}', status: '${j['status']}', agentName: who);
  }

  @override
  Future<Map<String, dynamic>> run(String runId) =>
      service.actionMap('spaces', 'service_run_get', body: {'run': runId});

  @override
  Future<void> cancel(String runId) async => service.actionMap('spaces', 'service_run_cancel', body: {'run': runId});

  @override
  Future<void> answer(String runId, String questionId, String answer) async =>
      service.actionMap('spaces', 'service_answer', body: {'run': runId, 'question': questionId, 'answer': answer});

  @override
  Future<List<({String role, String text, DateTime at})>> thread(String key) async => (await readThread(key)).lines;

  @override
  Future<AgentThread> readThread(String key) async {
    final j = await service.actionMap('spaces', 'service_thread', body: {'thread_key': key, 'limit': 60});
    return AgentThread(
      lines: [
        for (final m in (j['messages'] as List? ?? const []))
          if (m is Map)
            (role: '${m['role']}', text: '${m['text']}', at: DateTime.tryParse('${m['at']}') ?? DateTime.now()),
      ],
      spaceId: '${j['space_id'] ?? ''}',
      roomId: '${j['room_id'] ?? ''}',
    );
  }

  @override
  Future<void> clear(String key) async =>
      service.actionMap('spaces', 'service_thread_delete', body: {'thread_key': key});

  @override
  Future<({String spaceId, String roomId})?> openRoom(String chatId) async {
    final j = await service.actionMap('messenger', 'agent_open', body: {'chat': chatId});
    final space = '${j['space_id'] ?? ''}';
    final room = '${j['room_id'] ?? ''}';
    return space.isEmpty || room.isEmpty ? null : (spaceId: space, roomId: room);
  }
}

/// What an agent is shown about a chat: who and where it is, and its latest
/// messages (or just the selected ones). Media is named, not sent.
Map<String, dynamic> agentContextFor(
  BridgedChat chat,
  String platformName,
  List<BridgedMessage> messages, {
  Set<String>? only,
  int latest = 60,
}) {
  var picked = only == null
      ? messages
      : [
          for (final m in messages)
            if (only.contains(m.id)) m,
        ];
  if (picked.length > latest) picked = picked.sublist(picked.length - latest);
  return {
    'source': {
      'kind': 'messenger',
      'platform': platformName,
      'chat_id': chat.id,
      'title': chat.title,
      'chat_kind': chat.kind,
    },
    'messages': [
      for (final m in picked)
        if (!m.redacted)
          {
            'id': m.id,
            'sender': m.sender.name,
            'me': m.sender.me,
            'kind': m.kind,
            'text': m.body,
            'at': m.at.toIso8601String(),
          },
    ],
  };
}

/// The agent threads of one chat: loads what was asked before, asks more, and
/// follows each run until it has an answer.
class AgentChatController extends ChangeNotifier {
  AgentChatController(this.api, this._live, {required this.platform, required this.chatId});

  final AgentApi api;
  final LiveConnection _live;
  final String platform;
  final String chatId;

  final List<AgentExchange> exchanges = [];
  List<AgentChoice> choices = const [];

  /// Where this chat's agent thread lives on the node, once the node has said: its desk is there.
  String spaceId = '';
  String roomId = '';
  bool get hasDesk => spaceId.isNotEmpty && roomId.isNotEmpty;
  String? error;
  bool loaded = false;
  bool _disposed = false;
  int _seq = 0;

  /// The runs that have no answer yet.
  final Map<String, LiveReader> _following = {};

  /// One thread per chat, in the person's own workspace.
  String get threadKey => appL10n.messenger2(platform, chatId);

  Future<void> load() async {
    try {
      choices = await api.agents();
    } catch (_) {
      choices = [AgentChoice(id: 'brain', name: Brand.name, kind: 'brain')];
    }
    try {
      final thread = await api.readThread(threadKey);
      final lines = thread.lines;
      spaceId = thread.spaceId;
      roomId = thread.roomId;
      exchanges.clear();
      AgentExchange? open;
      for (final l in lines) {
        if (l.role == 'person') {
          open = AgentExchange(runId: 'history-${_seq++}', instruction: l.text, startedAt: l.at, status: 'done');
          exchanges.add(open);
        } else if (open != null) {
          open.reply = open.reply.isEmpty ? l.text : '${open.reply}\n\n${l.text}';
        }
      }
    } catch (_) {
      // No thread yet: nothing was asked.
    }
    // A chat that was never asked about has no thread, but its room (desk, whiteboard, routines) exists all the same.
    if (!hasDesk) {
      try {
        final room = await api.openRoom(chatId);
        if (room != null) {
          spaceId = room.spaceId;
          roomId = room.roomId;
        }
      } catch (_) {
        // No room: the desk stays closed, the chat works.
      }
    }
    loaded = true;
    _notify();
  }

  /// Asks an agent. [about] describes what it was shown, for the card.
  Future<AgentExchange?> ask(
    String instruction,
    Map<String, dynamic> context, {
    String agent = 'brain',
    String about = '',
    bool computer = true,
  }) async {
    error = null;
    try {
      final r = await api.start(
        agent: agent,
        instruction: instruction,
        threadKey: threadKey,
        context: context,
        computer: computer,
      );
      final e = AgentExchange(
        runId: r.runId,
        instruction: instruction,
        startedAt: DateTime.now(),
        status: r.status,
        agentName: r.agentName,
        about: about,
        agentId: agent,
        computer: computer,
      );
      exchanges.add(e);
      _notify();
      _follow(e);
      return e;
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
      _notify();
      return null;
    }
  }

  void _follow(AgentExchange e) {
    final reader = _following[e.runId] = LiveReader(
      _live,
      // A chat's first run makes the room it works in, so it is not known yet.
      LiveInterest(const {'work', 'room', 'asks'}, space: spaceId, room: roomId),
      () => _read(e),
      unheard: const Duration(milliseconds: 1500),
    );
    // It may have moved on before anyone listened.
    unawaited(reader.refresh());
  }

  Future<void> _read(AgentExchange e) async {
    try {
      final j = await api.run(e.runId);
      if (_disposed || !exchanges.contains(e)) return;
      e.status = '${j['status'] ?? e.status}';
      e.reply = '${j['reply'] ?? e.reply}';
      e.error = '${j['error'] ?? ''}';
      if (j['files'] is List) e.files = [for (final f in j['files'] as List) '$f'];
      final q = j['question'];
      if (q is Map) {
        e.questionId = '${q['id']}';
        e.question = '${q['question']}';
        e.options = [for (final o in (q['options'] as List? ?? const [])) '$o'];
      } else {
        e.questionId = '';
      }
      _notify();
      if (e.finished) {
        _following.remove(e.runId)?.close();
        await _settle(e);
      }
    } catch (_) {
      // The next change reads it again.
    }
  }

  void _stopFollowing() {
    for (final reader in _following.values) {
      reader.close();
    }
    _following.clear();
  }

  /// A finished run's `reply` is only the last thing the agent said. An agent that shows a card and
  /// then says a line has said two things, and the thread has both: so what the card shows is every
  /// agent line since the person's instruction, as it is when the chat is opened again.
  Future<void> _settle(AgentExchange e) async {
    try {
      final thread = await api.readThread(threadKey);
      // The first run of a chat makes its thread: only now does it have a room.
      spaceId = thread.spaceId;
      roomId = thread.roomId;
      final lines = thread.lines;
      final from = lines.lastIndexWhere((l) => l.role == 'person');
      // Only when the last thing the person said is this run's instruction: another run may have begun.
      if (from < 0 || lines[from].text.trim() != e.instruction.trim()) return;
      final said = [
        for (var i = from + 1; i < lines.length; i++)
          if (lines[i].role != 'person' && lines[i].text.trim().isNotEmpty) lines[i].text,
      ];
      if (said.isEmpty) return;
      e.reply = said.join('\n\n');
      _notify();
    } catch (_) {
      // The last line stays.
    }
  }

  Future<void> answer(AgentExchange e, String text) async {
    try {
      await api.answer(e.runId, e.questionId, text);
      e.questionId = '';
      e.status = 'running';
      _notify();
    } catch (err) {
      error = '$err';
      _notify();
    }
  }

  Future<void> cancel(AgentExchange e) async {
    try {
      await api.cancel(e.runId);
    } catch (_) {}
  }

  /// Forgets this chat's agent conversation (in Decillion too).
  Future<void> clear() async {
    _stopFollowing();
    try {
      await api.clear(threadKey);
    } catch (_) {}
    exchanges.clear();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopFollowing();
    super.dispose();
  }
}
