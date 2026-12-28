import 'package:buddy/src/data/providers.dart';
import 'package:buddy/src/shared/music/music_mini_bar.dart';
import 'package:buddy/src/shared/music/music_player.dart';
import 'package:buddy/src/shared/music/music_player_page.dart';
import 'package:buddy/src/shared/music/music_track.dart';
import 'package:buddy/src/shared/music/music_track_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_music_engine.dart';

const _one = MusicTrack(
  id: 'one',
  url: 'https://x/1.mp3',
  title: 'Hamsafar',
  artist: 'Googoosh',
  duration: Duration(minutes: 3, seconds: 7),
);
const _two = MusicTrack(id: 'two', url: 'https://x/2.mp3', title: 'Second', source: 'Sara');

/// A page that counts, to see that it is not rebuilt from scratch when the small player comes and goes.
class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int n = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        children: [
          TextButton(onPressed: () => setState(() => n++), child: Text('count $n')),
          const MusicTrackCard(track: _one),
          const MusicTrackCard(track: _two),
        ],
      ),
    ),
  );
}

void main() {
  late FakeMusicEngine engine;
  late ProviderContainer container;
  setUp(() {
    engine = FakeMusicEngine();
    container = ProviderContainer(
      overrides: [accountIdProvider.overrideWithValue('me'), musicEngineProvider.overrideWithValue(engine)],
    );
    addTearDown(container.dispose);
  });

  Future<void> show(WidgetTester tester) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: MusicPlayerHost(child: _Counter())),
    ),
  );

  testWidgets('a card says what it is and plays on a tap, and only one track plays at a time', (tester) async {
    await show(tester);
    expect(find.text('Hamsafar'), findsOneWidget);
    expect(find.text('Googoosh · 3:07'), findsOneWidget);
    expect(find.byType(MusicMiniBar), findsNothing);

    await tester.tap(find.text('Hamsafar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(engine.log, containsAllInOrder(['open one', 'play']));
    // The small player is above the pages now, with the track's name.
    expect(find.byType(MusicMiniBar), findsOneWidget);
    expect(find.descendant(of: find.byType(MusicMiniBar), matching: find.text('Hamsafar')), findsOneWidget);

    // Another track takes its place.
    await tester.tap(find.text('Second'));
    await tester.pump();
    expect(container.read(musicPlayerProvider).current?.id, 'two');
  });

  testWidgets('the pages keep what they were doing when the small player comes and goes', (tester) async {
    await show(tester);
    await tester.tap(find.text('count 0'));
    await tester.pump();
    expect(find.text('count 1'), findsOneWidget);

    await container.read(musicPlayerProvider.notifier).play(_one);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('count 1'), findsOneWidget, reason: 'the page was not made again');

    await container.read(musicPlayerProvider.notifier).close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MusicMiniBar), findsNothing);
    expect(find.text('count 1'), findsOneWidget);
  });

  testWidgets('the small player pauses, and its progress follows the track', (tester) async {
    await show(tester);
    await container.read(musicPlayerProvider.notifier).play(_one);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(musicPlayerProvider).playing, isTrue);
    await tester.tap(find.descendant(of: find.byType(MusicMiniBar), matching: find.byType(IconButton)).first);
    await tester.pump();
    expect(container.read(musicPlayerProvider).playing, isFalse);
  });

  testWidgets('the full player shows the track and its controls, and goes away with the music', (tester) async {
    await show(tester);
    await container.read(musicPlayerProvider.notifier).play(_one);
    await tester.pump();
    final context = tester.element(find.byType(_Counter));
    openMusicPlayer(context).ignore();
    await tester.pumpAndSettle();
    expect(find.byType(MusicPlayerPage), findsOneWidget);
    expect(find.text('Hamsafar'), findsWidgets);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byType(MusicMiniBar), findsNothing, reason: 'the small player stands aside');

    engine.at(const Duration(seconds: 7));
    await tester.pump();
    expect(find.text('0:07'), findsOneWidget);
    expect(find.text('-3:00'), findsOneWidget, reason: 'the length the sender gave, until the file says its own');

    await container.read(musicPlayerProvider.notifier).close();
    await tester.pumpAndSettle();
    expect(find.byType(MusicPlayerPage), findsNothing);
  });
}
