import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_message.dart';

/// Display names for the people in a bridged chat, by the sender id the network gave them.
///
/// A network does not always name a sender (a push that leaves the user out, a person who hides their name),
/// and the id it sends instead (`u123456`) is no name: it must never be shown as one. Such a sender gets the
/// name another of their messages carries; failing that, the other person's name in a direct chat, else
/// [unknown] ("Someone").
Map<String, String> bridgedMemberNames(List<BridgedMessage> messages, BridgedChat chat, String unknown) {
  final named = <String, String>{};
  for (final m in messages) {
    if (!m.sender.me && m.sender.id.isNotEmpty && m.sender.name.isNotEmpty) named[m.sender.id] = m.sender.name;
  }
  final out = <String, String>{};
  for (final m in messages) {
    if (m.sender.me || m.sender.id.isEmpty) continue;
    out[m.sender.id] = named[m.sender.id] ?? (chat.kind == 'dm' && chat.title.isNotEmpty ? chat.title : unknown);
  }
  return out;
}

/// The names to show for "… is typing": the node sends a name, or an empty string for someone it cannot name.
/// Never an id. Two unnamed people are one "Someone".
List<String> typingNames(List<String> raw, BridgedChat chat, String unknown) {
  final out = <String>[];
  for (final n in raw) {
    final name = n.trim().isNotEmpty ? n.trim() : (chat.kind == 'dm' && chat.title.isNotEmpty ? chat.title : unknown);
    if (!out.contains(name)) out.add(name);
  }
  return out;
}

/// What to call the sender of [m] in a place that has no member map (message details).
String senderLabel(BridgedMessage m, BridgedChat? chat, String unknown) {
  if (m.sender.name.isNotEmpty) return m.sender.name;
  return chat != null && chat.kind == 'dm' && chat.title.isNotEmpty ? chat.title : unknown;
}
