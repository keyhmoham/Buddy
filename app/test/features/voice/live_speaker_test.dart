import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/features/voice/live/device_voice.dart';
import 'package:tooti/src/features/voice/live/live_speaker.dart';

class _Player implements ClipPlayer {
  final played = <int>[];
  Completer<void>? playing;
  bool hold = false;
  Object? failWith;
  int stops = 0;

  @override
  Future<void> play(SpeechClip clip) async {
    played.add(clip.audio.first);
    if (failWith != null) throw failWith!;
    if (!hold) return;
    playing = Completer<void>();
    await playing!.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    final p = playing;
    if (p != null && !p.isCompleted) p.complete();
  }

  @override
  Future<void> dispose() async {}
}

class _Device implements DeviceVoice {
  final said = <String>[];
  int stops = 0;

  @override
  Future<bool> get available async => true;

  @override
  Future<void> say(String text) async => said.add(text);

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async {}
}

SpeechClip _clip(String text) => SpeechClip(Uint8List.fromList([text.length]), 'audio/wav');

void main() {
  test('says pieces in order, asking for the next while one plays', () async {
    final player = _Player();
    final asked = <String>[];
    final speaker = LiveSpeaker(
      player: player,
      fetch: (text) async {
        asked.add(text);
        return _clip(text);
      },
    );
    final done = <String>[];
    speaker.speak('one', () => done.add('one'));
    speaker.speak('three', () => done.add('three'));
    speaker.speak('seven!', () => done.add('seven'));
    expect(asked, ['one', 'three', 'seven!']); // all asked for at once
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(player.played, [3, 5, 6]);
    expect(done, ['one', 'three', 'seven']);
  });

  test('a piece the node cannot say is reported and skipped', () async {
    final player = _Player();
    final failures = <Object>[];
    final speaker = LiveSpeaker(
      player: player,
      onFailure: failures.add,
      fetch: (text) async {
        if (text == 'bad') throw StateError('no speech model');
        return _clip(text);
      },
    );
    final done = <String>[];
    speaker.speak('bad', () => done.add('bad'));
    speaker.speak('ok', () => done.add('ok'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(failures, hasLength(1));
    expect(player.played, [2]);
    expect(done, ['bad', 'ok']);
  });

  test('stop cuts off what plays and drops what waits, finishing each', () async {
    final player = _Player()..hold = true;
    final speaker = LiveSpeaker(player: player, fetch: (t) async => _clip(t));
    final done = <String>[];
    speaker.speak('first', () => done.add('first'));
    speaker.speak('second', () => done.add('second'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(player.played, [5]);

    await speaker.stop();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(player.played, [5], reason: 'the second piece never plays');
    expect(done.toSet(), {'first', 'second'});
    expect(done, hasLength(2), reason: 'each finishes exactly once');
  });

  test('with no node speech model the device says the pieces in order and the node is never asked', () async {
    final player = _Player();
    final device = _Device();
    var asked = 0;
    final speaker = LiveSpeaker(
      player: player,
      device: device,
      useDevice: () => true,
      fetch: (t) async {
        asked++;
        return _clip(t);
      },
    );
    final done = <String>[];
    speaker.speak('سلام', () => done.add('a'));
    speaker.speak('hello', () => done.add('b'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(device.said, ['سلام', 'hello']);
    expect(asked, 0);
    expect(player.played, isEmpty);
    expect(done, ['a', 'b']);
    await speaker.stop();
    expect(device.stops, 1);
  });

  test('with a node speech model on, the node speaks even when the device could', () async {
    final player = _Player();
    final device = _Device();
    final speaker = LiveSpeaker(player: player, device: device, useDevice: () => false, fetch: (t) async => _clip(t));
    speaker.speak('one', () {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(player.played, [3]);
    expect(device.said, isEmpty);
  });

  test('the device speaks Persian text in Persian and the rest in the fallback language', () {
    expect(voiceLanguageFor('سلام، حالت چطوره؟'), 'fa-IR');
    expect(voiceLanguageFor('Hello there'), 'en-US');
    expect(voiceLanguageFor('Hello there', fallback: 'de-DE'), 'de-DE');
    expect(voiceLanguageFor('سلام from Tooti and others'), 'en-US');
  });

  test('a piece the node cannot say is said by the device voice instead, in order', () async {
    final player = _Player();
    final device = _Device();
    final failures = <Object>[];
    final speaker = LiveSpeaker(
      player: player,
      device: device,
      useDevice: () => false,
      onFailure: failures.add,
      fetch: (t) async {
        if (t == 'bad') throw StateError('speech service down');
        return _clip(t);
      },
    );
    final done = <String>[];
    speaker.speak('ok', () => done.add('ok'));
    speaker.speak('bad', () => done.add('bad'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(player.played, [2]);
    expect(device.said, ['bad']);
    expect(failures, isEmpty);
    expect(done, ['ok', 'bad']);
  });

  test('a clip that will not play is said by the device voice instead', () async {
    final player = _Player()..failWith = StateError('sound refused');
    final device = _Device();
    final failures = <Object>[];
    final speaker = LiveSpeaker(player: player, device: device, useDevice: () => false, onFailure: failures.add, fetch: (t) async => _clip(t));
    final done = <String>[];
    speaker.speak('hello', () => done.add('hello'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(device.said, ['hello']);
    expect(failures, isEmpty);
    expect(done, ['hello']);
  });
}
