import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../domain/desk_models.dart';
import 'desk_api.dart';

/// A window pinned to the desk of a space's room.
typedef LibraryPin = ({String room, DeskPin pin});

/// The windows pinned in the rooms of a space, by its id: read when the space
/// is looked at. A room that does not answer is left out.
final libraryPinsProvider = FutureProvider.autoDispose.family<List<LibraryPin>, String>((ref, space) async {
  final service = ref.watch(tootiServiceProvider);
  final desks = ref.watch(deskApiProvider);
  final rooms = await service.fetchRoomsForSpace(space).catchError((_) => const <Never>[]);
  Future<List<LibraryPin>> read(String id, String name) async {
    try {
      final desk = await desks.get(space, id, timeout: const Duration(milliseconds: 1200));
      return [
        for (final pin in desk.pins)
          if (pin.id.isNotEmpty) (room: name, pin: pin),
      ];
    } catch (_) {
      return const [];
    }
  }

  final found = await Future.wait([
    read('home', appL10n.data('Hall')),
    for (final room in rooms)
      if (room.id.isNotEmpty) read(room.id, room.name.isEmpty ? appL10n.data('Room') : room.name),
  ]);
  String label(LibraryPin p) => p.pin.label.isEmpty ? appL10n.window : p.pin.label;
  return found.expand((pins) => pins).toList()
    ..sort((a, b) => a.room == b.room ? label(a).compareTo(label(b)) : a.room.compareTo(b.room));
});
