/// One piece of music (or any audio that is not a voice note) that the player can play, wherever it was sent:
/// a chat of any messenger, or a room of Decillion. Plain data, so the same player and the same queue serve both.
class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.url,
    required this.title,
    this.artist = '',
    this.source = '',
    this.chat = '',
    this.sentAt,
    this.duration = Duration.zero,
    this.mime = '',
    this.headers = const {},
  });

  /// What tells this track from every other, across chats and networks. The same track in the queue and in a list
  /// is the same id.
  final String id;

  /// Where it is streamed from.
  final String url;

  /// What the request for [url] carries (the session of the person, for a file of Decillion).
  final Map<String, String> headers;

  final String title;

  /// Who made it, when the file name says so ("Artist - Title"); empty otherwise.
  final String artist;

  /// Who shared it, when the network says.
  final String source;

  /// Where it was shared: the name of the chat or room.
  final String chat;

  /// When it was sent, to put the music of many chats in order.
  final DateTime? sentAt;

  /// Zero when the sender did not say.
  final Duration duration;
  final String mime;

  /// The second line under the title: the artist, else who shared it, else where.
  String get subtitle => artist.isNotEmpty
      ? artist
      : source.isNotEmpty
      ? source
      : chat;

  /// A track from what a file is called. Messengers send no tags, only the name, so "Artist - Title.mp3" gives the
  /// artist and the title, and anything else is the title without its extension.
  factory MusicTrack.named({
    required String id,
    required String url,
    required String name,
    String source = '',
    String chat = '',
    DateTime? sentAt,
    Duration duration = Duration.zero,
    String mime = '',
    Map<String, String> headers = const {},
  }) {
    final (artist, title) = _split(name);
    return MusicTrack(
      id: id,
      url: url,
      title: title,
      artist: artist,
      source: source,
      chat: chat,
      sentAt: sentAt,
      duration: duration,
      mime: mime,
      headers: headers,
    );
  }

  static (String, String) _split(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final bare = (dot > 0 && fileName.length - dot <= 5 ? fileName.substring(0, dot) : fileName)
        .replaceAll('_', ' ')
        .trim();
    final dash = RegExp(r'\s[-–—]\s').firstMatch(bare);
    if (dash == null) return ('', bare);
    final artist = bare.substring(0, dash.start).trim();
    final title = bare.substring(dash.end).trim();
    return artist.isEmpty || title.isEmpty ? ('', bare) : (artist, title);
  }
}

/// A stretch of a chat's or room's music, newest first, and where the next one begins ('' when this is the last).
class MusicPage {
  const MusicPage(this.tracks, {this.next = ''});
  final List<MusicTrack> tracks;
  final String next;
}

/// Where a track was found, so the player can go on with the music around it: the chat or room it was shared in.
class MusicSource {
  const MusicSource({required this.id, required this.title, required this.load});

  /// The same chat gives the same id, so tapping a second track of it only moves along its queue.
  final String id;
  final String title;

  /// The music of the source, a page at a time; [cursor] is '' for the first.
  final Future<MusicPage> Function(String cursor) load;
}
