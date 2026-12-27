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
