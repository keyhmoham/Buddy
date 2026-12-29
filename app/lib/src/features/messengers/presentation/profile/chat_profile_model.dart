import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_login.dart';
import '../../../../shared/profile/profile_model.dart';
import '../stories/profile_stories.dart';

/// What the profiles of a messenger share: the chat they were opened from, and
/// what the network says about whom.
abstract class ChatProfileModel extends ProfileModel {
  ChatProfileModel({required this.repo, required this.api, required this.chatId}) {
    repo.addListener(notifyListeners);
  }

  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;

  /// What the network answered; it says what it does not know.
  BridgedProfile? profile;

  BridgedChat? get chat => repo.chat(chatId);

  MessengerPlatform? get platform {
    final id = chat?.platform;
    return repo.platforms.where((p) => p.id == id).firstOrNull;
  }

  /// What they told in pictures, where the network has that.
  ProfileStories get stories => ProfileStories(
    FindSource(
      platform: profile?.platform ?? '',
      name: platform?.name ?? '',
      login: chat?.loginId ?? '',
      offers: const [],
    ),
    profile?.stories ?? const [],
  );

  Future<void> mute(bool on) => repo.setChatPrefs(chatId, muted: on);
  Future<void> pin(bool on) => repo.setChatPrefs(chatId, pinned: on);

  @override
  void dispose() {
    repo.removeListener(notifyListeners);
    super.dispose();
  }
}
