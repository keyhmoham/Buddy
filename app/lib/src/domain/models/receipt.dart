/// Whether something the person wrote was seen: what its ticks are drawn from,
/// in every chat of Decillion and of the messengers.
///
/// A chat keeps one mark, how far anyone else has read it (`readMarksProvider`),
/// and a message is seen once that mark reaches its [place]. So a receipt never
/// changes when a chat is read; only the mark moves.
class Receipt {
  const Receipt({this.chat = '', this.place = 0, this.seen = false, this.sending = false});

  /// The chat whose read mark counts; "" where nobody tells who read it, so
  /// the message is never said to be more than sent.
  final String chat;

  /// Where the message stands in the chat, on the scale of the chat's mark: a
  /// time ([placeAt]), or a messenger's own count.
  final int place;

  /// Known to be seen, whatever the mark says.
  final bool seen;

  /// It is still on its way.
  final bool sending;

  /// The place of what was written in a Decillion chat at [time]. A browser
  /// drops what is below a millisecond of every time alike, so both sides of a
  /// comparison lose it together.
  static int placeAt(DateTime time) => time.microsecondsSinceEpoch;

  @override
  bool operator ==(Object other) =>
      other is Receipt && other.chat == chat && other.place == place && other.seen == seen && other.sending == sending;

  @override
  int get hashCode => Object.hash(chat, place, seen, sending);
}

/// Someone who has read a message.
class MessageReader {
  const MessageReader({required this.id, required this.name, this.avatar = '', this.at});

  final String id;
  final String name;

  /// Their picture: a stored file's id in a Decillion chat, else what the
  /// messenger's own pictures are asked by.
  final String avatar;

  /// When, where the network says.
  final DateTime? at;
}

/// Who has read a message; not [complete] when more may have than anyone told.
class MessageReaders {
  const MessageReaders(this.readers, {this.complete = true});
  final List<MessageReader> readers;
  final bool complete;
}
