import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../data/providers.dart';
import '../../../data/repositories/messengers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../domain/models/space.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/music/music_track.dart';
import '../../conversation/data/room_music.dart';
import '../../messengers/data/messenger_music.dart';

part 'music_library.freezed.dart';

/// What the library has found of the person's music so far.
@freezed
abstract class MusicLibraryState with _$MusicLibraryState {
  const factory MusicLibraryState({
    /// The newest music of every chat and space looked through, newest first.
    @Default([]) List<MusicTrack> tracks,

    /// How many chats and spaces were looked through, and how many there are.
    @Default(0) int looked,
    @Default(0) int places,

    /// A batch is being read.
    @Default(true) bool busy,

    /// How many of the places could not be read (a network that was busy or signed out).
    @Default(0) int failed,
  }) = _MusicLibraryState;
}

typedef _Place = Future<List<MusicTrack>> Function();

/// All the music the person sent or received, in the spaces of Decillion and in every messenger, as far as it can be
/// found: no chat is kept on the node, so each one is asked for its audio when the page opens, the busiest first,
/// [_batch] at a time. Networks that cannot search old messages show less than the chat holds.
final musicLibraryProvider = NotifierProvider.autoDispose<MusicLibrary, MusicLibraryState>(MusicLibrary.new);

class MusicLibrary extends Notifier<MusicLibraryState> {
  /// How many chats and spaces are read by one ask for more, and how many of them at once.
  static const _batch = 24;
  static const _together = 4;

  List<_Place>? _places;
  int _next = 0;

  @override
  MusicLibraryState build() {
    ref.watch(accountIdProvider);
    unawaited(Future.microtask(more));
    return const MusicLibraryState();
  }

  Future<List<_Place>> _gather() async {
    final service = ref.read(tootiServiceProvider);
    final api = ref.read(messengerApiProvider);
    final List<Workspace> spaces;
    try {
      spaces = await ref.read(mySpacesProvider.future);
    } catch (_) {
      return const [];
    }
    final chats = [...?ref.read(messengersProvider)?.chats]..sort((a, b) => b.activityAt.compareTo(a.activityAt));
    return [
      for (final space in spaces)
        () async {
          final raw = await service.fetchFiles(space.id, limit: 100);
          return [
            for (final json in raw)
              if (UploadedFile.fromJson(json) case final f when f.isMusic)
                musicOfFile(f, url: service.fileContentUrl(f.id), headers: service.authHeaders(), chat: space.name),
          ];
        },
      if (api != null)
        for (final chat in chats)
          if (!chat.blocked) () async => (await musicOfChat(api, chatId: chat.id, title: chat.title).load('')).tracks,
    ];
  }

  /// Looks through the next chats and spaces.
  Future<void> more() async {
    if (!ref.mounted) return;
    state = state.copyWith(busy: true);
    final places = _places ??= await _gather();
    if (!ref.mounted) return;
    state = state.copyWith(places: places.length);
    final end = (_next + _batch).clamp(0, places.length);
    final found = <MusicTrack>[];
    var failed = 0;
    while (_next < end) {
      final group = places.sublist(_next, (_next + _together).clamp(0, end));
      _next += group.length;
      final reads = await Future.wait([
        for (final read in group) read().then<List<MusicTrack>?>((t) => t).catchError((Object _) => null),
      ]);
      for (final tracks in reads) {
        if (tracks == null) {
          failed++;
        } else {
          found.addAll(tracks);
        }
      }
      if (!ref.mounted) return;
      state = state.copyWith(tracks: _merged(found), looked: _next, failed: state.failed + failed);
      failed = 0;
    }
    if (ref.mounted) state = state.copyWith(busy: false, looked: _next);
  }

  bool get canLookFurther => _places != null && _next < _places!.length;

  /// What was found before and now, each track once, newest first.
  List<MusicTrack> _merged(List<MusicTrack> found) {
    final seen = <String>{};
    return [
      for (final t in [...state.tracks, ...found])
        if (seen.add(t.id)) t,
    ]..sort((a, b) => (b.sentAt ?? DateTime(0)).compareTo(a.sentAt ?? DateTime(0)));
  }
}
