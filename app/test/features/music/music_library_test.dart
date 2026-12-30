import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/music/data/music_library.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';
import '../messengers/fakes.dart';

LibraryItem _audio(String id, String name, {int ts = 1, bool voice = false}) => LibraryItem(
  kind: 'audio',
  messageId: id,
  ts: ts,
  sender: const BridgedSender(id: '@dana', name: 'Dana'),
  media: BridgedMedia(url: 'media/$id', mime: 'audio/mpeg', name: name, durationMs: 180000, voice: voice),
);

void main() {
  test('music of every chat and space comes together, newest first, each once', () async {
    final api = FakeMessengerApi()
      ..chatList = [chatOf(id: 'c1', title: 'Dana', activity: 9), chatOf(id: 'c2', title: 'Team', activity: 1)]
      ..libraryByKind['audio'] = LibraryPage(
        items: [_audio('m1', 'Googoosh - Hamsafar.mp3', ts: 2000), _audio('m2', 'older.mp3', ts: 1000)],
      );
    final repo = MessengerRepository(api);
    addTearDown(repo.dispose);
    await repo.init();
    final service = FakeTootiService();
    await service.uploadFile(FakeTootiService.atlasId, name: 'room song.mp3', mime: 'audio/mpeg', bytes: Uint8List(4));
    await service.uploadFile(FakeTootiService.atlasId, name: 'voice_1.webm', mime: 'audio/webm', bytes: Uint8List(4));
    final app = TestApp(service, messengers: repo);
    app.signIn();

    final sub = app.container.listen(musicLibraryProvider, (_, _) {});
    addTearDown(sub.close);
    while (sub.read().busy) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final library = sub.read();
    final titles = [for (final t in library.tracks) t.title];
    expect(titles, containsAll(['Hamsafar', 'older', 'room song']));
    expect(titles, isNot(contains('voice 1')), reason: 'a voice note is not music');
    // Both chats answer with the same message id: each is its own track, never listed twice.
    expect(library.tracks.where((t) => t.title == 'Hamsafar'), hasLength(2));
    expect({for (final t in library.tracks) t.id}, hasLength(library.tracks.length));
    expect(library.looked, library.places);
    expect(library.tracks.first.sentAt, isNotNull);
    final sorted = [...library.tracks]..sort((a, b) => b.sentAt!.compareTo(a.sentAt!));
    expect([for (final t in library.tracks) t.id], [for (final t in sorted) t.id]);
    final hamsafar = library.tracks.firstWhere((t) => t.title == 'Hamsafar');
    expect(hamsafar.artist, 'Googoosh');
    expect(hamsafar.chat, anyOf('Dana', 'Team'));
    expect(hamsafar.url, startsWith('http://example.test/media/'));
  });
}
