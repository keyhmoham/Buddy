import '../../../data/services/buddy_service.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/music/music_track.dart';

/// The room's files asked for at once.
const _page = 100;

/// The track of a music file shared in a room: its name gives the title (and the artist, as "Artist - Title").
MusicTrack musicOfFile(
  UploadedFile file, {
  required String url,
  required Map<String, String> headers,
  String chat = '',
}) => MusicTrack.named(
  id: 'room:${file.id}',
  url: url,
  name: file.name,
  chat: chat,
  sentAt: file.createdAt,
  duration: Duration(milliseconds: file.durationMs),
  mime: file.mime,
  headers: headers,
);

/// The music of the room a file was shared in, newest first; null where the file is in no room (a direct chat),
/// so it plays alone. [urlOf] and [headers] are how the room's files are fetched.
MusicSource? musicOfRoom(
  BuddyService service,
  UploadedFile file, {
  required String Function(UploadedFile file) urlOf,
  required Map<String, String> headers,
}) {
  if (file.spaceId.isEmpty) return null;
  return MusicSource(
    id: 'room:${file.spaceId}:${file.roomId}',
    title: '',
    load: (cursor) async {
      final offset = int.tryParse(cursor) ?? 0;
      final raw = await service.fetchFiles(file.spaceId, roomId: file.roomId, limit: _page, offset: offset);
      final music = [
        for (final json in raw)
          if (UploadedFile.fromJson(json) case final f when f.isMusic) f,
      ]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return MusicPage([
        for (final f in music) musicOfFile(f, url: urlOf(f), headers: headers),
      ], next: raw.length < _page ? '' : '${offset + _page}');
    },
  );
}
