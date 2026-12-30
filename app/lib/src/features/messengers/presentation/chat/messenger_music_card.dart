import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/repositories/messengers.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/music/music_track.dart';
import '../../../../shared/music/music_track_card.dart';
import '../../data/messenger_music.dart';

/// The music in a messenger's message, played by the app's one player on the music of the chat around it.
/// Draws nothing when the message carries no music.
class MessengerMusicCard extends ConsumerWidget {
  const MessengerMusicCard({super.key, required this.api, required this.message});

  final MessengerApi api;
  final BridgedMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(messengersProvider)?.chats ?? const [];
    final title =
        [
          for (final c in chats)
            if (c.id == message.chatId) c.title,
        ].firstOrNull ??
        '';
    final MusicTrack? track = musicOfMessage(api, message, chatTitle: title);
    if (track == null) return const SizedBox.shrink();
    return MusicTrackCard(
      track: track,
      mine: message.sender.me,
      source: musicOfChat(api, chatId: message.chatId, title: title),
    );
  }
}
