// Plays N speech clips one after the other through a live-voice clip player in a real browser, so a recording of the
// browser's audio elements (run.js) can tell whether each clip was heard whole and in order.
//   ?p=old  just_audio (what shipped)     ?p=new  the browser's audio element
import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'package:buddy/src/features/voice/live/clip_player_io.dart' as old;
import 'package:buddy/src/features/voice/live/clip_player_web.dart' as fresh;
import 'package:buddy/src/features/voice/live/live_speaker.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final params = Uri.base.queryParameters;
  final n = int.parse(params['n'] ?? '6');
  final ClipPlayer player = params['p'] == 'old' ? old.createClipPlayer() : fresh.createClipPlayer();
  final ClipPlayer shown = _Logged(player);
  final speaker = LiveSpeaker(
    player: shown,
    fetch: (text) async {
      final r = await http.get(Uri.parse('http://localhost:9101/clip/$text.mp3'));
      return SpeechClip(Uint8List.fromList(r.bodyBytes), 'audio/mpeg');
    },
    onFailure: (e) => web.console.log('FAIL $e'.toJS),
  );
  var done = 0;
  web.window.addEventListener(
    'click',
    ((web.Event _) {
      for (var i = 0; i < n; i++) {
        speaker.speak('$i', () {
          done++;
          web.console.log('SAID $i'.toJS);
          if (done == n) web.console.log('ALLDONE'.toJS);
        });
      }
    }).toJS,
  );
  web.console.log('READY'.toJS);
}

/// Reports the real error of a clip that would not play.
class _Logged implements ClipPlayer {
  _Logged(this.inner);

  final ClipPlayer inner;

  @override
  Future<void> play(SpeechClip clip) async {
    try {
      await inner.play(clip);
    } catch (e, st) {
      web.console.log('FAIL $e ${st.toString().split('\n').take(4).join(' / ')}'.toJS);
      rethrow;
    }
  }

  @override
  Future<void> stop() => inner.stop();

  @override
  Future<void> dispose() => inner.dispose();
}
