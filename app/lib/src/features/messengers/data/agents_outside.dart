import '../../../data/repositories/messenger_repository.dart';
import '../../../data/services/messenger_api.dart';

/// Turns on or off that agents answer in a messenger's own app for one account, then reads the networks again so the
/// page shows the new state.
Future<void> setAgentsOutside(
  MessengerApi api,
  MessengerRepository repo,
  String platform,
  String login, {
  required bool on,
}) async {
  await api.setAgentsOutside(platform, login, on: on);
  await repo.refreshPlatforms();
}
