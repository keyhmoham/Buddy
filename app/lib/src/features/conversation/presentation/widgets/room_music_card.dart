import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/providers.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../shared/music/music_track_card.dart';
import '../../data/room_music.dart';

/// A music file in a room or a direct chat, played by the app's one player on the music of the room around it.
class RoomMusicCard extends ConsumerWidget {
  const RoomMusicCard({
    super.key,
    required this.file,
    required this.url,
    required this.urlOf,
    required this.headers,
    required this.mine,
    required this.width,
  });

  final UploadedFile file;

  /// Where [file] is fetched from, and how any file of its room is ([urlOf]).
  final String url;
  final String Function(UploadedFile file) urlOf;
  final Map<String, String> headers;
  final bool mine;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MusicTrackCard(
    track: musicOfFile(file, url: url, headers: headers),
    source: musicOfRoom(ref.read(buddyServiceProvider), file, urlOf: urlOf, headers: headers),
    mine: mine,
    width: width,
  );
}
