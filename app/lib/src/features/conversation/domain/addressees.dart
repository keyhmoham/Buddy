import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';

/// Whom the words of a direct chat are for, besides the other person: the
/// agents they name.
class Addressees {
  const Addressees(this.peer, this.agents);

  /// The other side of the chat; null when it is not known.
  final ChatPeer? peer;

  /// The agents that can be named in it.
  final List<Bot> agents;

  /// The assistant's bot, "" when this node has none.
  String get assistantId => agents.where((b) => b.isBuiltin && b.id.isNotEmpty).firstOrNull?.id ?? '';

  /// Whether [bot] is the other side of the chat itself.
  bool isPeer(Bot bot) {
    final peer = this.peer;
    if (peer == null || !peer.isAgent) return false;
    return bot.id == peer.botId ||
        bot.accountId == peer.id ||
        bot.id == peer.id ||
        (peer.botId.isNotEmpty && bot.accountId == peer.botId);
  }

  /// The ids (account and bot) of the agent the chat is with.
  Set<String> get _peerIds => {
    ?_filled(peer?.id),
    ?_filled(peer?.botId),
    for (final b in agents)
      if (_isPeerRecord(b)) ...[?_filled(b.id), ?_filled(b.accountId)],
  };

  static String? _filled(String? id) => id == null || id.isEmpty ? null : id;

  bool _isPeerRecord(Bot b) {
    final peer = this.peer;
    return peer != null &&
        (b.accountId == peer.id ||
            b.id == peer.id ||
            (peer.botId.isNotEmpty && (b.id == peer.botId || b.accountId == peer.botId)));
  }

  static bool _names(String body, String handle) =>
      handle.isNotEmpty && RegExp('(^|[^a-z0-9-])@${RegExp.escape(handle)}\\b', caseSensitive: false).hasMatch(body);

  static String _handleOf(Bot b) => b.name.trim().toLowerCase().replaceFirst('@', '');

  /// Whether [body] or [mentions] address the built-in @decillion assistant.
  bool assistantNamed(String body, List<String> mentions) =>
      _names(body, 'decillion') ||
      agents.any(
        (a) =>
            a.isBuiltin &&
            !_isPeerRecord(a) &&
            (mentions.contains(a.id) ||
                (a.accountId.isNotEmpty && mentions.contains(a.accountId)) ||
                _names(body, _handleOf(a))),
      );

  /// The bots of the other agents that are named: neither the one the chat is
  /// with nor the assistant.
  List<String> othersNamed(String body, List<String> mentions) {
    final peers = _peerIds;
    final named = {
      for (final id in mentions)
        if (id.isNotEmpty && !peers.contains(id)) id,
    };
    return [
      for (final b in agents)
        if (!b.isBuiltin && !peers.contains(b.id) && !peers.contains(b.accountId))
          if (named.contains(b.id) ||
              named.contains(b.accountId) ||
              named.contains(b.name) ||
              _names(body, _handleOf(b)))
            b.id,
    ];
  }
}
