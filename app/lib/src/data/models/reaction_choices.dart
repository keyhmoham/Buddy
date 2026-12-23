import 'messenger.dart';

/// Which emoji may be put on a message of one chat: none, any single emoji, or a fixed set.
class ReactionChoices {
  const ReactionChoices({this.enabled = true, this.any = true, this.allowed = const []});

  /// What a chat's caps say, when nothing finer was asked: a listed set restricts, no list means any.
  factory ReactionChoices.fromCaps(BridgedCaps c) => ReactionChoices(enabled: c.reaction, any: c.allowedReactions.isEmpty, allowed: c.allowedReactions);

  /// The answer of `messenger.reactions`.
  factory ReactionChoices.fromJson(Map<String, dynamic> j) => ReactionChoices(
        enabled: j['reaction'] == true,
        any: j['any_emoji'] == true,
        allowed: [if (j['allowed_reactions'] case final List<Object?> list) for (final e in list) '$e'],
      );

  final bool enabled;
  final bool any;

  /// The set when [any] is false, spelled as the network spells it (this is what has to be sent).
  final List<String> allowed;

  static const usual = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

  /// An emoji without its presentation selector: networks differ on whether "❤️" carries it.
  static String bare(String emoji) => emoji.replaceAll('\uFE0F', '');

  /// The six offered first: the usual ones the chat takes, filled up from its own list.
  List<String> get quick {
    if (any || allowed.isEmpty) return usual;
    final byBare = {for (final e in allowed) bare(e): e};
    final out = {for (final e in usual) if (byBare[bare(e)] case final found?) found};
    for (final e in allowed) {
      if (out.length >= usual.length) break;
      out.add(e);
    }
    return out.toList();
  }

  /// Whether there is more to show than [quick].
  bool get hasMore => any || allowed.length > quick.length;
}
