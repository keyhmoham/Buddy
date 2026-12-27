import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/messengers/presentation/chat/animated_media.dart';
import 'package:buddy/src/features/messengers/presentation/chat/media_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

BridgedMessage _m(String kind, BridgedMedia media) => BridgedMessage(
  id: 'm1',
  chatId: 'c',
  sender: const BridgedSender(id: '@a', name: 'A'),
  kind: kind,
  body: '',
  ts: 1,
  media: media,
);

Future<void> _show(WidgetTester t, BridgedMessage m) async {
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MessageMediaView(message: m, api: FakeMessengerApi(), foreground: Colors.black),
      ),
    ),
  );
  await t.pump();
}

void main() {
  testWidgets('a GIF sent as mp4 is a looping clip, not a player card', (t) async {
    await _show(
      t,
      _m('video', const BridgedMedia(url: 'media/x', mime: 'video/mp4', gif: true, width: 200, height: 100)),
    );
    expect(find.byType(LoopingClip), findsOneWidget);
  });

  testWidgets('a video sticker plays as a clip and never as an image', (t) async {
    await _show(t, _m('sticker', const BridgedMedia(url: 'media/x', mime: 'video/webm')));
    expect(find.byType(LoopingClip), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a Lottie sticker uses the Lottie player', (t) async {
    await _show(t, _m('sticker', const BridgedMedia(url: 'media/x', mime: 'application/lottie+json')));
    expect(find.byType(LottieSticker), findsOneWidget);
  });

  testWidgets('an ordinary video keeps its play card', (t) async {
    await _show(t, _m('video', const BridgedMedia(url: 'media/x', mime: 'video/mp4')));
    expect(find.byType(LoopingClip), findsNothing);
  });
}
