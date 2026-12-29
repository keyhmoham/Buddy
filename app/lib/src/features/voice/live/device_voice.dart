import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// The device's own text-to-speech (Android, iOS, macOS, Windows, and the browser's speech synthesis on the web):
/// what Decillion speaks with until an admin turns on a speech model of the node (Admin → AI → Voice). Free, needs
/// no network, and the same voice the person already knows from their device.
abstract class DeviceVoice {
  /// Whether this device can speak at all (false on platforms the plugin does not cover, e.g. Linux).
  Future<bool> get available;

  /// Says [text] and returns when it has been said, or was cut off by [stop].
  Future<void> say(String text);

  Future<void> stop();

  Future<void> dispose();
}

/// The language to speak [text] in: Persian when it is written in Arabic script, else the app's own [fallback]
/// (a BCP-47 tag such as `en-US`). A device falls back to its default voice for a language it lacks.
String voiceLanguageFor(String text, {String fallback = 'en-US'}) {
  final arabic = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');
  final latin = RegExp('[A-Za-z]');
  final a = arabic.allMatches(text).length;
  return a > 0 && a >= latin.allMatches(text).length ? 'fa-IR' : fallback;
}

/// [DeviceVoice] over `flutter_tts`. The plugin is only touched on first use, so a platform without it (or a test)
/// never fails at construction.
class FlutterTtsVoice implements DeviceVoice {
  FlutterTtsVoice({this.fallbackLanguage = 'en-US'});

  final String fallbackLanguage;
  FlutterTts? _tts;
  Future<bool>? _available;
  String? _language;

  Future<FlutterTts> _engine() async {
    final existing = _tts;
    if (existing != null) return existing;
    final tts = FlutterTts();
    await tts.awaitSpeakCompletion(true);
    return _tts = tts;
  }

  @override
  Future<bool> get available => _available ??= _probe();

  Future<bool> _probe() async {
    try {
      final tts = await _engine();
      final languages = await tts.getLanguages;
      return languages is List && languages.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> say(String text) async {
    final tts = await _engine();
    final language = voiceLanguageFor(text, fallback: fallbackLanguage);
    if (language != _language) {
      _language = language;
      try {
        await tts.setLanguage(language);
      } catch (_) {
        // The device keeps its current voice.
      }
    }
    await tts.speak(text);
  }

  @override
  Future<void> stop() async {
    final tts = _tts;
    if (tts == null) return;
    try {
      await tts.stop();
    } catch (_) {
      // Nothing was playing.
    }
  }

  @override
  Future<void> dispose() => stop();
}
