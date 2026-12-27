import '../repositories/agent_overlay_repository.dart';
import '../services/node_messenger_api.dart';

/// Agent questions about a chat that lives on this device.
///
/// The node never holds such a chat, so the question travels with the messages the person chose
/// (`local_agent_ask`), and its thread is kept under `local:<chatId>`. Everything else is the node's
/// own agent API, unchanged.
class LocalAwareAgentApi implements AgentApi {
  LocalAwareAgentApi(this.inner, this.node);
  final AgentApi inner;
  final NodeMessengerApi node;

  static final _local = RegExp(r'^messenger:[^:]+:(lc_[0-9a-f]{32})$');

  /// The id of the on-device chat a thread key names, or null for any other thread.
  static String? chatOf(String key) => _local.firstMatch(key)?.group(1);

  String _key(String key) {
    final c = chatOf(key);
    return c == null ? key : 'local:$c';
  }

  @override
  Future<List<AgentChoice>> agents() => inner.agents();

  @override
  Future<({String runId, String status, String agentName})> start({
    required String agent,
    required String instruction,
    required String threadKey,
    required Map<String, dynamic> context,
    bool computer = true,
    bool memory = true,
    String submission = '',
  }) {
    final chat = chatOf(threadKey);
    if (chat == null) {
      return inner.start(
        agent: agent,
        instruction: instruction,
        threadKey: threadKey,
        context: context,
        computer: computer,
        memory: memory,
        submission: submission,
      );
    }
    final messages = [
      for (final m in (context['messages'] as List? ?? const []))
        if (m is Map) m.cast<String, Object?>(),
    ];
    return node.localAgentAsk(
      chat,
      instruction,
      agent,
      messages,
      computer: computer,
      memory: memory,
      submission: submission,
    );
  }

  @override
  Future<Map<String, dynamic>> run(String runId) => inner.run(runId);
  @override
  Future<void> cancel(String runId) => inner.cancel(runId);
  @override
  Future<void> answer(String runId, String questionId, String answer) => inner.answer(runId, questionId, answer);
  @override
  Future<List<({String role, String text, DateTime at})>> thread(String key) => inner.thread(_key(key));
  @override
  Future<AgentThread> readThread(String key) => inner.readThread(_key(key));
  @override
  Future<void> clear(String key) => inner.clear(_key(key));
  // A chat on this device is never seen by the node: it has no room there.
  @override
  Future<({String spaceId, String roomId})?> openRoom(String chatId) async =>
      chatId.startsWith('lc_') ? null : inner.openRoom(chatId);
}
