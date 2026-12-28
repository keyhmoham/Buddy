import 'package:buddy/src/data/providers.dart';
import 'package:buddy/src/shared/music/music_engine.dart';
import 'package:buddy/src/shared/music/music_player.dart';
import 'package:buddy/src/shared/music/music_track.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_music_engine.dart';

MusicTrack _t(int n) => MusicTrack(id: 't$n', url: 'https://x/$n.mp3', title: 'Song $n');

/// A chat whose music is [all] (newest first), [per] tracks to a page.
MusicSource _chat(List<MusicTrack> all, {int per = 2, List<String>? asked}) => MusicSource(
  id: 'chat',
  title: 'Friends',
  load: (cursor) async {
    asked?.add(cursor);
    final from = int.tryParse(cursor) ?? 0;
    final end = (from + per).clamp(0, all.length);
    return MusicPage(all.sublist(from, end), next: end < all.length ? '$end' : '');
  },
);

void main() {
  late FakeMusicEngine engine;
  late ProviderContainer c;
  setUp(() {
    engine = FakeMusicEngine();
    c = ProviderContainer(
      overrides: [accountIdProvider.overrideWithValue('me'), musicEngineProvider.overrideWithValue(engine)],
    );
    addTearDown(c.dispose);
  });
  MusicState now() => c.read(musicPlayerProvider);
  MusicPlayer player() => c.read(musicPlayerProvider.notifier);
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('a track\'s name', () {
    test('"Artist - Title.mp3" gives both, anything else is the title without its extension', () {
      MusicTrack named(String n) => MusicTrack.named(id: 'a', url: 'u', name: n, source: 'Sara');
      expect(
        (named('Googoosh - Hamsafar.mp3').artist, named('Googoosh - Hamsafar.mp3').title),
        ('Googoosh', 'Hamsafar'),
      );
      expect(named('my_new_song.m4a').title, 'my new song');
      expect(named('my_new_song.m4a').artist, '');
      expect(named('my_new_song.m4a').subtitle, 'Sara', reason: 'without an artist, who sent it');
      expect(named('v1.2 remix').title, 'v1.2 remix', reason: 'what follows the last dot is not always an extension');
    });
  });

  group('starting music', () {
    test('plays the tapped track at once, and the chat\'s older music follows it', () async {
      final all = [for (var i = 1; i <= 5; i++) _t(i)];
      await player().play(all[2], source: _chat(all));
      await settle();
      expect(now().current?.id, 't3');
      expect(engine.log, containsAllInOrder(['open t3', 'play']));
      // The newer ones are there for Previous, the older for Next, and each once.
      expect([for (final t in now().queue) t.id], ['t1', 't2', 't3', 't4', 't5']);
      expect(now().index, 2);
      expect(now().sourceTitle, 'Friends');
    });

    test('a track far back in the chat is found, with the music newer than it for Previous', () async {
      final all = [for (var i = 1; i <= 40; i++) _t(i)];
      await player().play(all[35], source: _chat(all));
      await settle();
      expect(now().current?.id, 't36');
      expect(now().queue.first.id, 't1');
      expect(now().queue.map((t) => t.id), contains('t37'));
      expect(now().queue[now().index].id, 't36');
      expect(now().queue.map((t) => t.id).toSet().length, now().queue.length, reason: 'no track twice');
    });

    test('a track the chat does not list plays alone', () async {
      final all = [for (var i = 1; i <= 4; i++) _t(i)];
      await player().play(_t(99), source: _chat(all));
      await settle();
      expect(now().queue.map((t) => t.id), ['t99']);
      expect(now().hasMore, isFalse);
    });

    test('a track tapped in the chat that already plays only moves along its queue', () async {
      final all = [for (var i = 1; i <= 4; i++) _t(i)];
      final asked = <String>[];
      final chat = _chat(all, asked: asked);
      await player().play(all[0], source: chat);
      await settle();
      final reads = asked.length;
      await player().play(all[3], source: chat);
      await settle();
      expect(now().current?.id, 't4');
      expect(asked.length, reads, reason: 'the chat is not read again');
    });

    test('a track with no chat plays alone', () async {
      await player().play(_t(1));
      await settle();
      expect(now().queue, hasLength(1));
      expect(now().hasMore, isFalse);
    });

    test('a chat that cannot be read does not stop the track', () async {
      final source = MusicSource(id: 'x', title: 'x', load: (_) async => throw StateError('offline'));
      await player().play(_t(1), source: source);
      await settle();
      expect(now().current?.id, 't1');
      expect(engine.log, contains('play'));
    });
  });

  group('going on', () {
    late List<MusicTrack> all;
    setUp(() async {
      all = [for (var i = 1; i <= 3; i++) _t(i)];
      await player().play(all[0], source: _chat(all));
      await settle();
    });

    test('a track that ends starts the next, and the queue\'s end stops it on its last track', () async {
      engine.finish();
      await settle();
      expect(now().current?.id, 't2');
      engine.finish();
      await settle();
      expect(now().current?.id, 't3');
      engine.log.clear();
      engine.finish();
      await settle();
      expect(now().current?.id, 't3');
      expect(engine.log, containsAllInOrder(['pause', 'seek 0']));
      expect(now().playing, isFalse);
    });

    test('repeat all goes round, repeat one plays the same again', () async {
      player().cycleRepeat();
      expect(now().repeat, MusicRepeat.all);
      await player().jumpTo(2);
      engine.finish();
      await settle();
      expect(now().current?.id, 't1');
      player().cycleRepeat();
      expect(now().repeat, MusicRepeat.one);
      engine.log.clear();
      engine.finish();
      await settle();
      expect(now().current?.id, 't1');
      expect(engine.log, containsAllInOrder(['seek 0', 'play']));
    });

    test('Previous restarts a track that has played a while, else goes back', () async {
      await player().next();
      await settle();
      expect(now().current?.id, 't2');
      engine.at(const Duration(seconds: 10));
      engine.log.clear();
      await player().previous();
      expect(engine.log, ['seek 0']);
      expect(now().current?.id, 't2');
      engine.at(const Duration(seconds: 1));
      await player().previous();
      await settle();
      expect(now().current?.id, 't1');
    });

    test('shuffle picks another track of the queue', () async {
      player().toggleShuffle();
      await player().next();
      await settle();
      expect(now().current?.id, isNot('t1'));
    });

    test('a track that cannot be played says so, and tapping play tries it again', () async {
      engine.failOn = 't2';
      await player().next();
      await settle();
      expect(now().failed, isTrue);
      expect(now().playing, isFalse);
      engine.failOn = null;
      await player().toggle();
      await settle();
      expect(now().failed, isFalse);
      expect(now().playing, isTrue);
    });

    test('play and pause, and pausing from outside (a voice note starts)', () async {
      expect(now().playing, isTrue);
      await player().toggle();
      expect(now().playing, isFalse);
      await player().toggle();
      expect(now().playing, isTrue);
      await player().pause();
      expect(now().playing, isFalse);
    });

    test('closing it stops the sound and puts the player away', () async {
      await player().close();
      expect(now().current, isNull);
      expect(engine.log.last, 'stop');
    });
  });
}
