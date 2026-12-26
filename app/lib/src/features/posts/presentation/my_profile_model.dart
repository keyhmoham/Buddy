import '../../../data/services/session_controller.dart';
import '../../../data/services/buddy_service.dart';
import '../../../shared/profile/profile_model.dart';
import 'author_posts.dart';

/// The signed-in person's own profile: who they say they are, what they have
/// and what they wrote.
class MyProfileModel extends ProfileModel with AuthorPosts {
  MyProfileModel({required this.service, required this.session});

  @override
  final BuddyService service;
  final SessionController session;

  String displayName = '';
  String bio = '';

  /// Null until it was read.
  int? credits, bots, spaces;

  bool _read = false;

  String get accountId => session.session?.accountId ?? '';
  String get handle => session.session?.handle ?? 'guest';
  String get name => displayName.isEmpty ? handle : displayName;

  @override
  bool get ready => _read;

  @override
  Future<void> read() async {
    await readAlso(() async {
      final profile = (await service.fetchMyMetadata())['profile'];
      if (profile is! Map) return;
      displayName = '${profile['displayName'] ?? ''}'.trim();
      bio = '${profile['bio'] ?? ''}'.trim();
    });
    _read = true;
    notifyListeners();
    await Future.wait([
      readAlso(() => readPosts(accountId)),
      readAlso(() async => credits = (await service.fetchWallet()).available),
      readAlso(() async => bots = (await service.fetchBots()).length),
      readAlso(() async => spaces = (await service.fetchSpaces()).length),
    ]);
  }

  Future<void> edit({required String displayName, required String bio}) async {
    await service.updateMetadata([
      {'op': 'set', 'path': 'profile/displayName', 'value': displayName},
      {'op': 'set', 'path': 'profile/bio', 'value': bio},
    ]);
    this.displayName = displayName;
    this.bio = bio;
  }

  Future<void> setAvatar(String fileId) async {
    await session.setAvatar(fileId);
    notifyListeners();
  }

  Future<void> publish(String body) async {
    await service.createPost(body);
    await readPosts(accountId);
  }
}
