import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../core/l10n/l10n.dart';
import '../../../core/live/live_connection.dart';
import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/services/buddy_service.dart';
import 'live_speaker.dart';
import 'live_voice_model.dart';

/// Which voice roles the node serves (Admin → AI → Voice): true when on.
class LiveVoiceConfig {
  const LiveVoiceConfig({this.speech = false, this.transcription = false, this.deviceSpeech = false});

  /// The node's speech model is on. Off is the default: Decillion then speaks with the device's own voice.
  final bool speech;

  /// The node's transcription model is on (on from the start: the node's own tinyasr).
  final bool transcription;

  /// The device can speak (its own text-to-speech).
  final bool deviceSpeech;

  /// Live voice listens with the node's transcription model and answers with the node's speech model when that is
  /// on, else with the device's voice.
  bool get ready => transcription && (speech || deviceSpeech);

  LiveVoiceConfig withDevice(bool available) =>
      LiveVoiceConfig(speech: speech, transcription: transcription, deviceSpeech: available);
}

/// What a live voice chat asks of the Decillion node. What you say becomes a
/// note like any typed one — so its brain, memory, tools and your credits work
/// exactly as in the text chat — and only the ears and mouth are voice models.
abstract class LiveVoiceBackend {
  Future<LiveVoiceConfig> config();

  /// One short piece of a turn as text; "" when nothing was recognized.
  Future<String> transcribeChunk(Uint8List wav);

  /// Say [text] with the node's speech model.
  Future<SpeechClip> speak(String text);

  /// Send what was said as a note; resolves with its id.
  Future<String> sendNote(String text);

  /// The note's answer as it is written, whole each time, for as long as it
  /// is listened to.
  Stream<LiveSnapshot> answers(String noteId);
}

/// The live voice backend of one direct chat (your own Buddy, or an agent),
/// over the node's `users` actions.
class ServiceLiveVoiceBackend implements LiveVoiceBackend {
  ServiceLiveVoiceBackend(this.service, this.live, {required this.peer});

  final BuddyService service;
  final LiveConnection live;

  /// The chat's peer id, as the messenger addresses it (your own id for your
  /// personal Buddy).
  final String peer;

  String get _me => service.session?.accountId ?? '';

  @override
  Future<LiveVoiceConfig> config() async {
    final out = await service.voiceConfig();
    return LiveVoiceConfig(speech: out['speech'] == true, transcription: out['transcription'] == true);
  }

  @override
  Future<String> transcribeChunk(Uint8List wav) async {
    final out = await service.voiceTranscribeChunk(audio: wav, mime: 'audio/wav');
    return '${out['text'] ?? ''}'.trim();
  }

  @override
  Future<SpeechClip> speak(String text) async {
    final out = await service.voiceSpeak(text);
    final audio = '${out['audio'] ?? ''}';
    if (audio.isEmpty) throw LiveVoiceException(appL10n.noSpeechCameBack);
    final mime = '${out['mime'] ?? ''}';
    return SpeechClip(base64Decode(audio), mime.isEmpty ? 'audio/wav' : mime);
  }

  @override
  Future<String> sendNote(String text) async {
    final sent = await service.sendDirectMessage(peer, text, voice: true);
    return sent.id;
  }

  @override
  Stream<LiveSnapshot> answers(String noteId) {
    late final StreamController<LiveSnapshot> out;
    LiveReader? reader;
    Timer? again;

    Future<void> read() async {
      try {
        final list = await service.dmList(peer, limit: 30);
        if (!out.isClosed) out.add(parseLiveSnapshot(list, noteId: noteId, me: _me));
      } catch (_) {
        // The answer may be complete by now, and nothing more would be said of it.
        if (!out.isClosed) again = Timer(const Duration(seconds: 2), () => reader?.refresh());
      }
    }

    // What is being written comes with the event itself.
    bool take(LiveEvent event) {
      final writer = event.writers.where((w) => w.key == noteId).firstOrNull;
      if (writer == null) return false;
      if (writer.extra['deciding'] != true) out.add(LiveSnapshot(answer: LiveAnswer(writer.text, done: false)));
      return true;
    }

    out = StreamController(
      onListen: () {
        reader = LiveReader(
          live,
          LiveInterest(const {'answers', 'direct'}, among: {_me, peer}),
          read,
          unheard: const Duration(milliseconds: 300),
          take: take,
        );
        unawaited(reader!.refresh());
      },
      onCancel: () {
        again?.cancel();
        reader?.close();
        unawaited(out.close());
      },
    );
    return out.stream;
  }
}
