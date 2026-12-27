import 'live_event.dart';

/// An agent at work: what it is doing and the answer it is writing.
class LiveWriter {
  const LiveWriter({required this.key, this.agent = '', this.detail = '', this.text = '', this.extra = const {}});

  final String key;
  final String agent;
  final String detail;
  final String text;
  final Map<String, dynamic> extra;
}

/// Puts together the answers being written. The node sends an answer whole
/// once and then only what was added to it; this holds the text so far for as
/// long as the connection lasts.
class LiveWriters {
  final Map<String, Map<String, LiveWriter>> _by = {};

  void clear() => _by.clear();

  /// The writers of [e] with their whole text; null when the beginning of one
  /// is missing, so the conversation has to be read again.
  List<LiveWriter>? read(LiveEvent e) {
    final place = '${e.topic}|${e.room}|${e.people.join(',')}';
    final before = _by[place] ?? const {};
    final now = <String, LiveWriter>{};
    for (final raw in e.data['writers'] as List? ?? const []) {
      if (raw is! Map) continue;
      final key = '${raw['key']}';
      final had = before[key];
      if (raw['kept'] == true && had == null) {
        _by.remove(place);
        return null;
      }
      now[key] = LiveWriter(
        key: key,
        agent: '${raw['agent'] ?? ''}',
        detail: '${raw['detail'] ?? ''}',
        text: raw['kept'] == true ? '${had!.text}${raw['add'] ?? ''}' : '${raw['text'] ?? ''}',
        extra: raw['extra'] is Map ? (raw['extra'] as Map).cast<String, dynamic>() : const {},
      );
    }
    _by[place] = now;
    return [...now.values];
  }
}
