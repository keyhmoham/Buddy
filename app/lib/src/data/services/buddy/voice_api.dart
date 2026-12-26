import 'dart:async';
import 'dart:convert';
import 'buddy_api.dart';

/// Calls, speech and the assistant's own memory.
mixin VoiceApi on BuddyApi {
  Future<Map<String, dynamic>> callStart(String to, {bool video = false}) =>
      actionMap('users', 'call_start', body: {'to': to, 'video': video});

  Future<Map<String, dynamic>> callAccept(String id) =>
      actionMap('users', 'call_accept', body: {'id': id});

  Future<Map<String, dynamic>> callDecline(String id) =>
      actionMap('users', 'call_decline', body: {'id': id});

  Future<Map<String, dynamic>> callEnd(String id) =>
      actionMap('users', 'call_end', body: {'id': id});

  Future<Map<String, dynamic>> callIncoming() =>
      actionMap('users', 'call_incoming');

  /// Poll a call (`users.call_poll`: id, since?).
  Future<Map<String, dynamic>> callPoll(String id, {String after = ''}) =>
      actionMap('users', 'call_poll',
          body: {'id': id, if (after.isNotEmpty) 'since': after});

  Future<Map<String, dynamic>> callSignal(
    String id, {
    required String kind,
    required String payload,
  }) =>
      actionMap('users', 'call_signal',
          body: {'id': id, 'kind': kind, 'payload': payload});

  Future<Map<String, dynamic>> brainRetry(String message) =>
      actionMap('users', 'brain_retry', body: {'message': message});

  Future<Map<String, dynamic>> brainRooms() =>
      actionMap('users', 'brain_rooms');

  /// [space] is a room/project id the personal assistant may read (`json:"space"`).
  Future<Map<String, dynamic>> brainRoomSet(String space,
          {required bool allowed}) =>
      actionMap('users', 'brain_room_set',
          body: {'space': space, 'allowed': allowed});

  Future<Map<String, dynamic>> brainMemoryGet() =>
      actionMap('users', 'brain_memory_get');

  /// Set personal-assistant notes (`users.brain_memory_set`: {notes}).
  Future<Map<String, dynamic>> brainMemorySet(Map<String, dynamic> body) {
    final notes = '${body['notes'] ?? ''}';
    return actionMap('users', 'brain_memory_set', body: {'notes': notes});
  }

  /// A direct conversation as the node sends it (`users.dm_list`), unparsed:
  /// messages, proposals and `agents_working`.
  Future<Map<String, dynamic>> dmList(String peer, {int limit = 40}) =>
      actionMap('users', 'dm_list', body: {'peer': peer, 'limit': limit});

  /// Saved-messages / self DM thread (brain proposals + agents_working).
  Future<Map<String, dynamic>> dmListSelf({int limit = 40}) =>
      dmList(session?.accountId ?? '', limit: limit);

  /// Which live-voice roles the node has on ({speech, transcription, live}).
  Future<Map<String, dynamic>> voiceConfig() =>
      actionMap('users', 'voice_config');

  /// One short piece of a live voice turn, turned into text by the node's
  /// transcription model (`users.voice_transcribe_chunk` → `{text}`). It
  /// neither answers nor speaks: that happens once, for the whole turn.
  Future<Map<String, dynamic>> voiceTranscribeChunk({
    required List<int> audio,
    required String mime,
  }) =>
      actionMap('users', 'voice_transcribe_chunk',
          body: {'audio': base64Encode(audio), 'mime': mime},
          timeout: const Duration(seconds: 20));

  /// Text said aloud by the node's speech model (`users.voice_speak` →
  /// `{audio, mime}`: base64 WAV or MP3 to play).
  Future<Map<String, dynamic>> voiceSpeak(String text) =>
      actionMap('users', 'voice_speak',
          body: {'text': text}, timeout: const Duration(seconds: 45));
}
