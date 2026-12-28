import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/domain/models/uploaded_file.dart';
import 'package:buddy/src/features/conversation/data/room_music.dart';
import 'package:buddy/src/features/messengers/data/messenger_music.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import 'fakes.dart';

BridgedMessage _message(BridgedMedia media, {String kind = 'audio'}) =>
    msg('m1', '', ts: 5000, name: 'Dana', kind: kind, media: media);

void main() {
  final api = FakeMessengerApi();

  group('what a messenger message plays as', () {
    test('audio is a track named by its file, from who sent it, in its chat', () {
      final track = musicOfMessage(
        api,
        _message(
          const BridgedMedia(url: 'm/1', mime: 'audio/mpeg', name: 'Googoosh - Hamsafar.mp3', durationMs: 187000),
        ),
        chatTitle: 'Friends',
      )!;
      expect(track.id, 'messenger:chat1:m1');
      expect((track.artist, track.title), ('Googoosh', 'Hamsafar'));
      expect(track.source, 'Dana');
      expect(track.chat, 'Friends');
      expect(track.duration, const Duration(seconds: 187));
      expect(track.url, 'http://example.test/m/1');
      expect(track.sentAt, DateTime.fromMillisecondsSinceEpoch(5000));
    });

    test('a voice note is not music', () {
      expect(musicOfMessage(api, _message(const BridgedMedia(url: 'm/1', mime: 'audio/ogg', voice: true))), isNull);
    });

    test('a message that is not audio is not music, one the network calls audio is, whatever its type says', () {
      expect(
        musicOfMessage(
          api,
          _message(
            const BridgedMedia(url: 'm/1', mime: 'image/png'),
            kind: 'image',
          ),
        ),
        isNull,
      );
      expect(
        musicOfMessage(api, _message(const BridgedMedia(url: 'm/1', mime: 'application/octet-stream'))),
        isNotNull,
      );
      expect(musicOfMessage(api, msg('m2', 'hello')), isNull);
    });

    test('a chat\'s music is asked of its network as audio, not voice, a page at a time', () async {
      api.libraryByKind['audio'] = LibraryPage(
        items: [
          LibraryItem(
            kind: 'audio',
            messageId: 'a',
            ts: 1,
            sender: const BridgedSender(id: '@d', name: 'Dana'),
            media: const BridgedMedia(url: 'm/a', mime: 'audio/mpeg', name: 'one.mp3'),
          ),
        ],
        next: 'cursor-2',
      );
      final source = musicOfChat(api, chatId: 'chat1', title: 'Friends');
      final page = await source.load('');
      expect(api.libraryAsked.last, 'audio');
      expect(page.tracks.single.id, 'messenger:chat1:a');
      expect(page.next, 'cursor-2');
      expect(source.id, 'messenger:chat1');
    });
  });

  group('what a file of a room plays as', () {
    UploadedFile file(String name, String mime, {bool voice = false}) =>
        UploadedFile(id: name, name: name, mime: mime, size: 1, voice: voice, spaceId: 'space', roomId: 'room');

    test('music is told from a recording', () {
      expect(file('song.mp3', 'audio/mpeg').isMusic, isTrue);
      expect(file('song.flac', 'audio/flac').isMusic, isTrue);
      expect(file('voice_12.webm', 'audio/webm').isMusic, isFalse);
      expect(file('note.ogg', 'audio/ogg').isMusic, isFalse);
      expect(file('song.mp3', 'audio/mpeg', voice: true).isMusic, isFalse);
      expect(file('photo.png', 'image/png').isMusic, isFalse);
    });

    test('a file in no room plays alone, one in a room brings the room\'s music', () async {
      final service = FakeBuddyService();
      final alone = UploadedFile(id: 'f', name: 'a.mp3', mime: 'audio/mpeg', size: 1);
      expect(musicOfRoom(service, alone, urlOf: (f) => f.contentUrl, headers: const {}), isNull);
      final source = musicOfRoom(service, file('a.mp3', 'audio/mpeg'), urlOf: (f) => 'u/${f.id}', headers: const {})!;
      expect(source.id, 'room:space:room');
    });
  });
}
