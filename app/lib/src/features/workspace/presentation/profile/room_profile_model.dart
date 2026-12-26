import '../../../../data/services/buddy_service.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/profile/profile_model.dart';

/// A room of a space: what it is for, and what was said there last.
class RoomProfileModel extends ProfileModel {
  RoomProfileModel({
    required this.service,
    this.roomId = '',
    this.name = '',
    this.spaceId = '',
  });

  final BuddyService service;

  /// Empty when only its [name] is known.
  final String roomId;
  final String name;

  /// Where it is looked for first.
  final String spaceId;

  RoomProfile? room;

  @override
  bool get ready => room != null;

  @override
  Future<void> read() async => room = await service.fetchRoomProfile(
    roomId.isNotEmpty ? roomId : await _find(),
  );

  Future<String> _find() async {
    final spaces = [
      if (spaceId.isNotEmpty) spaceId,
      for (final s in await service.fetchSpaces())
        if (s.id != spaceId) s.id,
    ];
    for (final space in spaces) {
      final rooms = await service.fetchRoomsForSpace(space);
      final found =
          rooms.where((r) => r.name == name).firstOrNull ??
          rooms.where((r) => r.name.contains(name)).firstOrNull;
      if (found != null) return found.id;
    }
    throw const ProfileNotFound();
  }

  /// A room is joined with its space.
  Future<void> join() async {
    await service.joinSpace(room!.spaceId);
    await load();
  }
}
