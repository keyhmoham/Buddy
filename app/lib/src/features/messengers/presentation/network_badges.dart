import '../../../core/brand/brand.dart';
import '../../../domain/models/chat_summary.dart';
import 'network_mark.dart';

/// The id of the badge for Decillion's own chats (people, agents and rooms that
/// are not on another messenger).
const decillionNetwork = 'decillion';

/// One badge: a messenger and how many chats it has in the list.
class NetworkBadge {
  const NetworkBadge({required this.id, required this.name, required this.chats});
  final String id;
  final String name;
  final int chats;
}

/// The badges to show, Decillion first, then each messenger by how many chats
/// it has (ties by name). A messenger with no chat has no badge, and neither does
/// one that is not connected: [connected] is the set of connected network ids, or
/// null when that is not known yet (then only the chats decide).
List<NetworkBadge> networkBadgesOf(Iterable<ChatSummary> chats, {Set<String>? connected}) {
  var own = 0;
  final byNetwork = <String, int>{};
  for (final c in chats) {
    if (c.isTooti || c.home) continue;
    if (!c.isBridged) {
      own++;
    } else if (connected == null || connected.map(canonicalNetwork).contains(canonicalNetwork(c.network))) {
      final id = canonicalNetwork(c.network);
      byNetwork[id] = (byNetwork[id] ?? 0) + 1;
    }
  }
  final others = [for (final e in byNetwork.entries) NetworkBadge(id: e.key, name: networkName(e.key), chats: e.value)]
    ..sort((a, b) {
      final byCount = b.chats.compareTo(a.chats);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
  return [if (own > 0) NetworkBadge(id: decillionNetwork, name: Brand.name, chats: own), ...others];
}
