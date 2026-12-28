import '../../../data/services/messenger_api.dart';
import '../../../domain/models/messenger_message.dart';
import '../../../shared/music/music_track.dart';

/// How many tracks of a chat are asked for at once.
const _page = 30;

/// The track of a message that carries music (audio that is not a voice note), or null when it carries none.
MusicTrack? musicOfMessage(MessengerApi api, BridgedMessage message, {String chatTitle = ''}) {
  final media = message.media;
  if (media == null || media.voice) return null;
  if (message.kind != 'audio' && !media.mime.startsWith('audio/')) return null;
  final url = api.mediaUrl(media.url, chat: message.chatId);
  if (url == null || url.isEmpty) return null;
  return MusicTrack.named(
    id: 'messenger:${message.chatId}:${message.id}',
    url: url,
    name: media.name.isEmpty ? chatTitle : media.name,
    source: message.sender.name,
    chat: chatTitle,
    sentAt: message.ts > 0 ? DateTime.fromMillisecondsSinceEpoch(message.ts) : null,
    duration: Duration(milliseconds: media.durationMs),
    mime: media.mime,
  );
}

/// The music of a chat, as the node sorts it (`audio`, not `voice`), read a page at a time from its network.
MusicSource musicOfChat(MessengerApi api, {required String chatId, required String title}) => MusicSource(
  id: 'messenger:$chatId',
  title: title,
  load: (cursor) async {
    final page = await api.library(chatId, kind: 'audio', before: cursor, limit: _page);
    return MusicPage([
      for (final item in page.items)
        if (item.media != null)
          ?musicOfMessage(
            api,
            BridgedMessage(
              id: item.messageId,
              chatId: chatId,
              sender: item.sender,
              kind: 'audio',
              body: '',
              ts: item.ts,
              media: item.media,
            ),
            chatTitle: title,
          ),
    ], next: page.next);
  },
);
