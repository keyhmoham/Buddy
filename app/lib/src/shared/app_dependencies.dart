

import '../data/messenger_plugins/plugin_host.dart';
import '../data/repositories/agent_overlay_repository.dart';
import '../data/repositories/messenger_repository.dart';
import '../data/services/bale_pay_gateway.dart';
import '../data/services/buddy_service.dart';
import '../data/services/messenger_api.dart';
import '../data/services/session_controller.dart';
import 'pet/decillion_look.dart';
import 'widgets/avatar.dart';

/// What every page of the app is given: the session, the server service and
/// the repositories. Built once, by `createAppDependencies` in `app/`.
class AppDependencies {
  AppDependencies({
    required this.sessionController,
    required this.service,
    this.messengerApi,
    this.balePay,
    this.messengers,
    this.agentApi,
    this.messengerPlugins,
  }) {
    // Avatars anywhere in the app show their pictures through this service.
    Avatars.resolve = service.avatarImage;
    DecillionLook.fetch = service.fetchDmAssistant;
  }

  /// Wiring with a pre-built service (used by tests with a fake service).
  factory AppDependencies.withService(BuddyService service) {
    final sessionController = SessionController(service);
    return AppDependencies(
      sessionController: sessionController,
      service: service,
    );
  }

  final SessionController sessionController;
  final BuddyService service;

  /// The node's messenger features and what is built on them; null where there are none
  /// (tests, or a build that does not include messengers).
  final MessengerApi? messengerApi;

  /// Credits through Bale; null where this build has no payments gateway.
  final BalePayApi? balePay;
  final MessengerRepository? messengers;
  final AgentApi? agentApi;

  /// The messenger plugins of the node (they draw messages and add composer entries).
  final MessengerPluginHost? messengerPlugins;
}
