import '../../../../data/services/buddy_service.dart';
import '../../../../domain/models/bot.dart';
import '../../../../domain/models/profile.dart';
import '../../../../domain/models/space.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../../conversation/presentation/widgets/new_room_dialog.dart';
import 'listed_chat.dart';

/// A space: what it is, its rooms, its people and agents, what it used, and
/// what the reader ([me]) may change about it.
class SpaceProfileModel extends ProfileModel with ListedChat {
  SpaceProfileModel({
    required this.service,
    required this.me,
    this.spaceId = '',
    this.name = '',
  });

  @override
  final BuddyService service;
  final String me;

  /// Empty when only its [name] is known.
  final String spaceId;
  final String name;

  SpaceProfile? space;
  List<SpaceMember> members = const [];
  List<Bot> agents = const [];
  List<WorkspaceRoom> rooms = const [];
  Map<String, dynamic> usage = const {};

  @override
  bool get ready => space != null;

  bool get isMember => space?.amMember ?? false;

  /// What the reader is here: "owner", "admin", "member", "guest" or "".
  String get role =>
      space?.ownerId == me && me.isNotEmpty
      ? 'owner'
      : members.where((m) => m.id == me).firstOrNull?.role ?? '';
  bool get isOwner => role == 'owner';

  /// Owners and admins change the space, its rooms and its members.
  bool get canManage => isOwner || role == 'admin';

  @override
  Future<void> read() async {
    var id = spaceId;
    if (id.isEmpty) {
      final all = await service.fetchSpaces();
      id = (all.where((s) => s.name == name).firstOrNull ??
              all.where((s) => s.name.contains(name)).firstOrNull ??
              (throw const ProfileNotFound()))
          .id;
    }
    // With the members, or the page would first offer less than the reader may
    // do. Someone who is not in it does not get them.
    final (said, _) = await (
      service.fetchSpaceProfile(id),
      readAlso(
        () async => members = [
          for (final m in await service.fetchSpaceMembers(id))
            SpaceMember.fromJson(m),
        ],
      ),
    ).wait;
    space = said;
    notifyListeners();
    if (!isMember) return;
    await Future.wait([
      readAlso(() async => rooms = await service.fetchRoomsForSpace(id)),
      readAlso(
        () async => agents = [
          for (final b in await service.fetchSpaceBots(id))
            if (b.isAgent) b,
        ],
      ),
      readAlso(() async => usage = await service.fetchUsageSummary(id)),
      readListed(service.fetchProjectChats, (c) => c.spaceId == id),
    ]);
  }

  /// Runs [change] on the node, then reads the space as it is now.
  Future<void> _then(Future<void> Function(String id) change) async {
    await change(space!.id);
    await load();
  }

  Future<void> join() => _then(service.joinSpace);

  /// Changes only what is given.
  Future<void> edit({String? name, String? description, bool? public}) => _then(
    (id) => service.updateSpace(
      id,
      name: name,
      description: description,
      public: public,
    ),
  );

  Future<void> setAvatar(String fileId) =>
      _then((id) => service.setSpaceAvatar(id, fileId));

  Future<void> addRoom(NewRoom room) => _then(
    (id) => service.createRoom(
      id,
      room.name,
      '',
      purpose: room.purpose,
      icon: room.icon,
      color: room.color,
    ),
  );

  Future<void> deleteRoom(WorkspaceRoom room) =>
      _then((_) => service.deleteRoom(room.id));

  Future<void> invite(String accountId, String role) =>
      _then((id) => service.inviteToSpace(id, accountId, role: role));

  Future<void> setRole(SpaceMember member, String role) =>
      _then((id) => service.setMemberRole(id, member.id, role));

  Future<void> remove(SpaceMember member) =>
      _then((id) => service.removeSpaceMember(id, member.id));

  /// Sets the most credits the space may spend.
  Future<void> setBudget(Map<String, dynamic> body) =>
      service.invokeAction('finance', 'budget_set', body: body);

  Future<void> leave() => service.leaveSpace(space!.id);
  Future<void> delete() => service.deleteSpace(space!.id);
}
