import 'package:flutter/foundation.dart' show setEquals;

/// Something changed on the node (its `docs/live.md`): what kind of thing, and
/// where. It does not say what the thing now is, except in [data] for what is
/// never stored (who is typing) or too frequent to ask for (a messenger's
/// messages).
class LiveEvent {
  const LiveEvent(
    this.topic, {
    this.space = '',
    this.room = '',
    this.id = '',
    this.people = const [],
    this.data = const {},
  });

  factory LiveEvent.fromJson(Map<String, dynamic> j) => LiveEvent(
    '${j['topic'] ?? ''}',
    space: '${j['space'] ?? ''}',
    room: '${j['room'] ?? ''}',
    id: '${j['id'] ?? ''}',
    people: [for (final p in j['people'] as List? ?? const []) '$p'],
    data: j['data'] is Map ? (j['data'] as Map).cast<String, dynamic>() : const {},
  );

  /// Events may have been missed: everything on screen is read again.
  static const everything = LiveEvent('*');

  final String topic;
  final String space;
  final String room;
  final String id;
  final List<String> people;
  final Map<String, dynamic> data;

  bool get isEverything => topic == '*';

  /// Whether it belongs to the conversation of these two (one person twice:
  /// their own notes), and not to another one of either.
  bool isBetween(String a, String b) => setEquals(people.toSet(), {a, b});

  /// Who writes an answer now, for the topics that say so.
  List<LiveWriter> get writers => [...(data['writers'] as List? ?? const []).whereType<LiveWriter>()];

  LiveEvent withData(Map<String, dynamic> data) =>
      LiveEvent(topic, space: space, room: room, id: id, people: people, data: data);
}

/// What a part of the app wants to hear of. An empty field does not limit it.
class LiveInterest {
  const LiveInterest(this.topics, {this.space = '', this.room = '', this.id = '', this.among = const {}});

  final Set<String> topics;
  final String space;
  final String room;
  final String id;

  /// Only what concerns nobody else: a conversation is the two in it.
  final Set<String> among;

  bool covers(LiveEvent e) =>
      e.isEverything ||
      topics.contains(e.topic) &&
          (space.isEmpty || e.space.isEmpty || e.space == space) &&
          (room.isEmpty || e.room.isEmpty || e.room == room) &&
          (id.isEmpty || e.id == id) &&
          (among.isEmpty || among.containsAll(e.people));
}

/// An agent at work: what it is doing and the answer it is writing.
class LiveWriter {
  const LiveWriter({required this.key, this.agent = '', this.detail = '', this.text = '', this.extra = const {}});

  final String key;
  final String agent;
  final String detail;
  final String text;
  final Map<String, dynamic> extra;
}
