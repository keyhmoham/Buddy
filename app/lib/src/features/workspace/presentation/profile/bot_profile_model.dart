import '../../../../data/services/buddy_service.dart';
import '../../../../domain/models/bot.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/profile/profile_model.dart';

/// An agent or an app: what it is, how it runs, and whether it already works
/// in the space the profile was opened from ([spaceId]).
class BotProfileModel extends ProfileModel {
  BotProfileModel({
    required this.service,
    required this.isAgent,
    this.botId = '',
    this.name = '',
    this.spaceId = '',
  });

  final BuddyService service;
  final bool isAgent;

  /// Empty when only its [name] is known.
  final String botId;
  final String name;
  final String spaceId;

  BotProfile? bot;
  bool inSpace = false;

  /// There is a space to add it to.
  bool get canAdd => spaceId.isNotEmpty;

  @override
  bool get ready => bot != null;

  @override
  Future<void> read() async {
    List<Bot> here = const [];
    Future<void> readHere() => readAlso(() async {
      if (canAdd) here = await service.fetchSpaceBots(spaceId);
    });
    var id = botId;
    if (id.isEmpty) {
      await readHere();
      bool named(Bot b) =>
          b.name == name && (isAgent ? b.isAgent : b.isTool && !b.isSandbox);
      // One that is in the space may not be in the person's own list.
      id = ((await service.fetchBots()).where(named).firstOrNull ??
              here.where(named).firstOrNull ??
              (throw const ProfileNotFound()))
          .id;
      bot = await service.fetchBotProfile(id);
    } else {
      bot = await service.fetchBotProfile(id);
      notifyListeners();
      await readHere();
    }
    inSpace = here.any((b) => b.id == id);
  }

  Future<void> addToSpace() async {
    await service.addBotToSpace(spaceId, bot!.id);
    inSpace = true;
  }
}
